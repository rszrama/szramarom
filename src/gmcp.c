/***************************************************************************
 *  GMCP (Generic Mud Communication Protocol, telnet option 201).
 *
 *  The server offers IAC WILL GMCP on connect.  After IAC DO, it accepts
 *  Core.Hello and Core.Supports.Set/Add/Remove, and sends Char.Base,
 *  Char.Status, Char.Vitals, and Room.Info to playing descriptors.
 *  Payloads go through write_to_descriptor so they are MCCP-compressed
 *  when the client also negotiated COMPRESS2.
 ***************************************************************************/

#if defined(macintosh)
#include <types.h>
#else
#include <sys/types.h>
#include <sys/time.h>
#endif

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "merc.h"
#include "telnet.h"
#include "mccp.h"
#include "gmcp.h"

#define GMCP_JSON_SIZE  (MAX_STRING_LENGTH * 2)

typedef struct gmcp_support GMCP_SUPPORT;

struct gmcp_support
{
    char *name;
    int version;
    GMCP_SUPPORT *next;
};

struct gmcp_data
{
    char *client;
    char *version;
    GMCP_SUPPORT *supports;
    bool supports_set;
    bool base_sent;
    int last_hp;
    int last_maxhp;
    int last_mana;
    int last_maxmana;
    int last_move;
    int last_maxmove;
    int last_gold;
    int last_silver;
    int last_exp;
    int last_tnl;
    int last_level;
    int last_align;
    int last_pos;
    CHAR_DATA *last_fighting;
    int last_opp_hp;
    int last_room;
};

static const char *gmcp_dirs[] = { "n", "e", "s", "w", "u", "d" };

static const char *gmcp_sectors[] = {
    "inside", "city", "field", "forest", "hills", "mountain",
    "swim", "noswim", "unused", "air", "desert"
};

/* --------- small string / JSON helpers --------- */

static void
gmcp_strcat (char *buf, size_t size, const char *s)
{
    size_t len;

    if (buf == NULL || s == NULL || size == 0)
        return;
    len = strlen (buf);
    if (len >= size - 1)
        return;
    strncat (buf, s, size - len - 1);
}

static void
gmcp_strip_colour (char *out, size_t size, const char *in)
{
    size_t o = 0;

    if (out == NULL || size == 0)
        return;
    out[0] = '\0';
    if (in == NULL)
        return;

    while (*in != '\0' && o + 1 < size)
    {
        if (*in == '{' && in[1] != '\0')
        {
            if (in[1] == '{')
            {
                out[o++] = '{';
                in += 2;
                continue;
            }
            in += 2;            /* skip {X colour code */
            continue;
        }
        /* Strip ANSI CSI sequences if any slipped through. */
        if (*in == '\033' && in[1] == '[')
        {
            in += 2;
            while (*in != '\0' && !((*in >= '@' && *in <= '~')))
                in++;
            if (*in != '\0')
                in++;
            continue;
        }
        out[o++] = *in++;
    }
    out[o] = '\0';
}

static void
gmcp_json_escape (char *out, size_t size, const char *in)
{
    size_t o = 0;
    char stripped[MAX_STRING_LENGTH];
    const char *s;

    gmcp_strip_colour (stripped, sizeof (stripped), in ? in : "");
    s = stripped;
    if (size == 0)
        return;
    while (*s != '\0' && o + 2 < size)
    {
        unsigned char c = (unsigned char) *s++;

        if (c == '\\' || c == '"')
        {
            if (o + 3 >= size)
                break;
            out[o++] = '\\';
            out[o++] = (char) c;
        }
        else if (c == '\n')
        {
            if (o + 3 >= size)
                break;
            out[o++] = '\\';
            out[o++] = 'n';
        }
        else if (c == '\r')
        {
            if (o + 3 >= size)
                break;
            out[o++] = '\\';
            out[o++] = 'r';
        }
        else if (c == '\t')
        {
            if (o + 3 >= size)
                break;
            out[o++] = '\\';
            out[o++] = 't';
        }
        else if (c < 32)
        {
            continue;
        }
        else
            out[o++] = (char) c;
    }
    out[o] = '\0';
}

static void
gmcp_json_str (char *buf, size_t size, const char *key, const char *value,
               bool comma)
{
    char esc[MAX_STRING_LENGTH];
    char tmp[MAX_STRING_LENGTH + 64];

    gmcp_json_escape (esc, sizeof (esc), value ? value : "");
    sprintf (tmp, "%s\"%s\":\"%s\"", comma ? "," : "", key, esc);
    gmcp_strcat (buf, size, tmp);
}

static void
gmcp_json_int (char *buf, size_t size, const char *key, long value,
               bool comma)
{
    char tmp[128];

    sprintf (tmp, "%s\"%s\":%ld", comma ? "," : "", key, value);
    gmcp_strcat (buf, size, tmp);
}

static const char *
gmcp_position_name (int pos)
{
    switch (pos)
    {
        case POS_DEAD:      return "dead";
        case POS_MORTAL:    return "mortally wounded";
        case POS_INCAP:     return "incapacitated";
        case POS_STUNNED:   return "stunned";
        case POS_SLEEPING:  return "sleeping";
        case POS_RESTING:   return "resting";
        case POS_SITTING:   return "sitting";
        case POS_FIGHTING:  return "fighting";
        case POS_STANDING:  return "standing";
        default:            return "unknown";
    }
}

static const char *
gmcp_sex_name (int sex)
{
    switch (sex)
    {
        case SEX_MALE:    return "male";
        case SEX_FEMALE:  return "female";
        default:          return "none";
    }
}

static const char *
gmcp_class_name (CHAR_DATA * ch)
{
    if (ch == NULL || IS_NPC (ch)
        || ch->class < 0 || ch->class >= MAX_CLASS)
        return "mobile";
    return class_table[ch->class].name;
}

static const char *
gmcp_race_name (CHAR_DATA * ch)
{
    if (ch == NULL)
        return "unknown";
    return race_table[ch->race].name;
}

static int
gmcp_tnl (CHAR_DATA * ch)
{
    int tnl;

    if (ch == NULL || IS_NPC (ch) || ch->pcdata == NULL)
        return 0;
    tnl = (ch->level + 1) * exp_per_level (ch, ch->pcdata->points) - ch->exp;
    return tnl < 0 ? 0 : tnl;
}

static const char *
gmcp_char_name (CHAR_DATA * ch)
{
    if (ch == NULL)
        return "";
    if (IS_NPC (ch) && ch->short_descr != NULL && ch->short_descr[0] != '\0')
        return ch->short_descr;
    return ch->name ? ch->name : "";
}

/* Controlled character (switched imm: the body they are in). */
static CHAR_DATA *
gmcp_body (DESCRIPTOR_DATA * d)
{
    if (d == NULL || d->gmcp == NULL || d->connected != CON_PLAYING)
        return NULL;
    return d->character;
}

static bool
gmcp_package_ok (DESCRIPTOR_DATA * d, const char *package)
{
    GMCP_SUPPORT *s;
    const char *dot;

    if (d == NULL || d->gmcp == NULL || package == NULL)
        return FALSE;

    /* Until the client sends Core.Supports.Set, send all packages. */
    if (!d->gmcp->supports_set)
        return TRUE;

    for (s = d->gmcp->supports; s != NULL; s = s->next)
    {
        if (!str_cmp (s->name, package))
            return TRUE;
        /* "Char" enables Char.Vitals, Char.Status, Char.Base, etc. */
        dot = strchr (package, '.');
        if (dot != NULL && (size_t) (dot - package) == strlen (s->name)
            && !str_prefix (s->name, package))
            return TRUE;
    }
    return FALSE;
}

/*
 * Write IAC SB GMCP <package> <json> IAC SE through the normal output
 * path (so MCCP compresses it when active).  0xFF in the payload is
 * doubled as required by telnet.
 */
static void
gmcp_send (DESCRIPTOR_DATA * d, const char *package, const char *json)
{
    unsigned char out[GMCP_JSON_SIZE + 128];
    size_t n = 0;
    const unsigned char *p;

    if (d == NULL || package == NULL || json == NULL)
        return;
    if (!gmcp_package_ok (d, package))
        return;

    out[n++] = IAC;
    out[n++] = SB;
    out[n++] = TELOPT_GMCP;

    for (p = (const unsigned char *) package; *p != '\0' && n + 3 < sizeof (out); p++)
    {
        if (*p == IAC)
        {
            out[n++] = IAC;
            out[n++] = IAC;
        }
        else
            out[n++] = *p;
    }
    if (n + 3 < sizeof (out))
        out[n++] = ' ';
    for (p = (const unsigned char *) json; *p != '\0' && n + 4 < sizeof (out); p++)
    {
        if (*p == IAC)
        {
            out[n++] = IAC;
            out[n++] = IAC;
        }
        else
            out[n++] = *p;
    }
    if (n + 2 <= sizeof (out))
    {
        out[n++] = IAC;
        out[n++] = SE;
    }
    write_to_descriptor (d, (char *) out, (int) n);
}

static void
gmcp_clear_supports (GMCP_DATA * g)
{
    GMCP_SUPPORT *s, *next;

    if (g == NULL)
        return;
    for (s = g->supports; s != NULL; s = next)
    {
        next = s->next;
        free (s->name);
        free (s);
    }
    g->supports = NULL;
}

static void
gmcp_add_support (GMCP_DATA * g, const char *token)
{
    char name[128];
    int version = 0;
    const char *sp;
    size_t nlen;
    GMCP_SUPPORT *s;

    if (g == NULL || token == NULL || token[0] == '\0')
        return;

    sp = strchr (token, ' ');
    if (sp != NULL)
    {
        nlen = (size_t) (sp - token);
        version = atoi (sp + 1);
    }
    else
        nlen = strlen (token);
    if (nlen == 0 || nlen >= sizeof (name))
        return;
    memcpy (name, token, nlen);
    name[nlen] = '\0';

    for (s = g->supports; s != NULL; s = s->next)
    {
        if (!str_cmp (s->name, name))
        {
            s->version = version;
            return;
        }
    }

    s = (GMCP_SUPPORT *) calloc (1, sizeof (*s));
    if (s == NULL)
        return;
    s->name = (char *) malloc (nlen + 1);
    if (s->name == NULL)
    {
        free (s);
        return;
    }
    memcpy (s->name, name, nlen + 1);
    s->version = version;
    s->next = g->supports;
    g->supports = s;
}

static void
gmcp_remove_support (GMCP_DATA * g, const char *token)
{
    char name[128];
    const char *sp;
    size_t nlen;
    GMCP_SUPPORT *s, *prev = NULL;

    if (g == NULL || token == NULL)
        return;
    sp = strchr (token, ' ');
    nlen = sp ? (size_t) (sp - token) : strlen (token);
    if (nlen == 0 || nlen >= sizeof (name))
        return;
    memcpy (name, token, nlen);
    name[nlen] = '\0';

    for (s = g->supports; s != NULL; prev = s, s = s->next)
    {
        if (!str_cmp (s->name, name))
        {
            if (prev)
                prev->next = s->next;
            else
                g->supports = s->next;
            free (s->name);
            free (s);
            return;
        }
    }
}

/* Extract a quoted string value for "key" from a simple JSON object. */
static bool
gmcp_json_get_string (const char *json, const char *key, char *out,
                      size_t out_size)
{
    char pattern[128];
    const char *p, *q;
    size_t o = 0;

    if (json == NULL || key == NULL || out == NULL || out_size == 0)
        return FALSE;
    out[0] = '\0';
    sprintf (pattern, "\"%s\"", key);
    p = strstr (json, pattern);
    if (p == NULL)
        return FALSE;
    p += strlen (pattern);
    while (*p == ' ' || *p == '\t')
        p++;
    if (*p != ':')
        return FALSE;
    p++;
    while (*p == ' ' || *p == '\t')
        p++;
    if (*p != '"')
        return FALSE;
    p++;
    for (q = p; *q != '\0' && *q != '"'; q++)
    {
        if (*q == '\\' && q[1] != '\0')
            q++;
        if (o + 1 >= out_size)
            break;
        out[o++] = *q;
    }
    out[o] = '\0';
    return TRUE;
}

/*
 * Walk a JSON array of strings (["Char 1","Room 1"]) and invoke cb
 * for each.  Good enough for Core.Supports.* from Mudlet.
 */
static void
gmcp_foreach_string (const char *json,
                     void (*cb) (GMCP_DATA *, const char *), GMCP_DATA * g)
{
    const char *p;
    char token[128];
    size_t o;
    bool in_string = FALSE, escape = FALSE;

    if (json == NULL || cb == NULL || g == NULL)
        return;

    for (p = json; *p != '\0'; p++)
    {
        if (!in_string)
        {
            if (*p == '"')
            {
                in_string = TRUE;
                escape = FALSE;
                o = 0;
            }
            continue;
        }
        if (escape)
        {
            if (o + 1 < sizeof (token))
                token[o++] = *p;
            escape = FALSE;
            continue;
        }
        if (*p == '\\')
        {
            escape = TRUE;
            continue;
        }
        if (*p == '"')
        {
            token[o] = '\0';
            cb (g, token);
            in_string = FALSE;
            continue;
        }
        if (o + 1 < sizeof (token))
            token[o++] = *p;
    }
}

/* --------- enable / disable --------- */

static void
gmcp_send_server_supports (DESCRIPTOR_DATA * d)
{
    bool saved;

    if (d == NULL || d->gmcp == NULL)
        return;
    /* Bypass the client's filter so this advertisement always goes out. */
    saved = d->gmcp->supports_set;
    d->gmcp->supports_set = FALSE;
    gmcp_send (d, "Core.Supports.Set",
               "[\"Char 1\",\"Char.Base 1\",\"Char.Status 1\","
               "\"Char.Vitals 1\",\"Room 1\",\"Room.Info 1\"]");
    d->gmcp->supports_set = saved;
}

static GMCP_DATA *
gmcp_enable (DESCRIPTOR_DATA * d)
{
    if (d == NULL)
        return NULL;
    if (d->gmcp == NULL)
    {
        d->gmcp = (GMCP_DATA *) calloc (1, sizeof (GMCP_DATA));
        if (d->gmcp == NULL)
            return NULL;
        d->gmcp->last_room = -1;
        d->gmcp->last_opp_hp = -1;
        d->gmcp->last_hp = -1;
    }
    gmcp_send_server_supports (d);
    if (d->connected == CON_PLAYING)
        gmcp_snapshot (d);
    return d->gmcp;
}

void
end_gmcp (DESCRIPTOR_DATA * d)
{
    if (d == NULL || d->gmcp == NULL)
        return;
    free (d->gmcp->client);
    free (d->gmcp->version);
    gmcp_clear_supports (d->gmcp);
    free (d->gmcp);
    d->gmcp = NULL;
}

void
end_gmcp_and_notify (DESCRIPTOR_DATA * d)
{
    static const unsigned char wont[] = { IAC, WONT, TELOPT_GMCP };

    if (d == NULL)
        return;
    end_gmcp (d);
    write_to_socket (d->descriptor, (const char *) wont, 3);
}

void
offer_gmcp (DESCRIPTOR_DATA * d)
{
    static const unsigned char will[] = { IAC, WILL, TELOPT_GMCP };

    if (d == NULL)
        return;
    write_to_socket (d->descriptor, (const char *) will, 3);
}

void
gmcp_handle_option (DESCRIPTOR_DATA * d, int command)
{
    if (d == NULL)
        return;

    if (command == DO)
        gmcp_enable (d);
    else if (command == DONT)
        end_gmcp (d);
    else if (command == WILL)
    {
        /* Unusual; treat as a request and agree, then enable. */
        unsigned char buf[3];

        buf[0] = IAC;
        buf[1] = DO;
        buf[2] = TELOPT_GMCP;
        write_to_descriptor (d, (char *) buf, 3);
        gmcp_enable (d);
    }
    else if (command == WONT)
        end_gmcp (d);
}

/* --------- outbound packages --------- */

static void
gmcp_send_vitals (DESCRIPTOR_DATA * d, CHAR_DATA * ch)
{
    char json[512];

    if (d == NULL || d->gmcp == NULL || ch == NULL)
        return;

    json[0] = '\0';
    gmcp_strcat (json, sizeof (json), "{");
    gmcp_json_int (json, sizeof (json), "hp", ch->hit, FALSE);
    gmcp_json_int (json, sizeof (json), "maxhp", ch->max_hit, TRUE);
    gmcp_json_int (json, sizeof (json), "mana", ch->mana, TRUE);
    gmcp_json_int (json, sizeof (json), "maxmana", ch->max_mana, TRUE);
    gmcp_json_int (json, sizeof (json), "moves", ch->move, TRUE);
    gmcp_json_int (json, sizeof (json), "maxmoves", ch->max_move, TRUE);
    gmcp_strcat (json, sizeof (json), "}");
    gmcp_send (d, "Char.Vitals", json);

    d->gmcp->last_hp = ch->hit;
    d->gmcp->last_maxhp = ch->max_hit;
    d->gmcp->last_mana = ch->mana;
    d->gmcp->last_maxmana = ch->max_mana;
    d->gmcp->last_move = ch->move;
    d->gmcp->last_maxmove = ch->max_move;
}

static void
gmcp_send_status (DESCRIPTOR_DATA * d, CHAR_DATA * ch)
{
    char json[GMCP_JSON_SIZE];
    CHAR_DATA *opp;
    int tnl, opp_hp = 0;

    if (d == NULL || d->gmcp == NULL || ch == NULL)
        return;

    tnl = gmcp_tnl (ch);
    json[0] = '\0';
    gmcp_strcat (json, sizeof (json), "{");
    gmcp_json_str (json, sizeof (json), "name", gmcp_char_name (ch), FALSE);
    gmcp_json_int (json, sizeof (json), "level", ch->level, TRUE);
    gmcp_json_str (json, sizeof (json), "class", gmcp_class_name (ch), TRUE);
    gmcp_json_str (json, sizeof (json), "race", gmcp_race_name (ch), TRUE);
    gmcp_json_int (json, sizeof (json), "alignment", ch->alignment, TRUE);
    gmcp_json_int (json, sizeof (json), "gold", ch->gold, TRUE);
    gmcp_json_int (json, sizeof (json), "silver", ch->silver, TRUE);
    gmcp_json_int (json, sizeof (json), "exp", ch->exp, TRUE);
    gmcp_json_int (json, sizeof (json), "tnl", tnl, TRUE);
    gmcp_json_str (json, sizeof (json), "position",
                   gmcp_position_name (ch->position), TRUE);

    opp = ch->fighting;
    if (opp != NULL)
    {
        char esc[MAX_STRING_LENGTH];
        char hpbuf[32];

        if (opp->max_hit > 0)
            opp_hp = opp->hit * 100 / opp->max_hit;
        else
            opp_hp = 0;
        if (opp_hp < 0)
            opp_hp = 0;
        if (opp_hp > 100)
            opp_hp = 100;
        gmcp_json_escape (esc, sizeof (esc), gmcp_char_name (opp));
        gmcp_strcat (json, sizeof (json), ",\"fighting\":{\"name\":\"");
        gmcp_strcat (json, sizeof (json), esc);
        sprintf (hpbuf, "\",\"hp\":%d}", opp_hp);
        gmcp_strcat (json, sizeof (json), hpbuf);
    }
    else
        gmcp_strcat (json, sizeof (json), ",\"fighting\":null");

    gmcp_strcat (json, sizeof (json), "}");
    gmcp_send (d, "Char.Status", json);

    d->gmcp->last_gold = ch->gold;
    d->gmcp->last_silver = ch->silver;
    d->gmcp->last_exp = ch->exp;
    d->gmcp->last_tnl = tnl;
    d->gmcp->last_level = ch->level;
    d->gmcp->last_align = ch->alignment;
    d->gmcp->last_pos = ch->position;
    d->gmcp->last_fighting = opp;
    d->gmcp->last_opp_hp = opp ? opp_hp : -1;
}

static void
gmcp_send_base (DESCRIPTOR_DATA * d, CHAR_DATA * ch)
{
    char json[MAX_STRING_LENGTH];

    if (d == NULL || d->gmcp == NULL || ch == NULL)
        return;

    json[0] = '\0';
    gmcp_strcat (json, sizeof (json), "{");
    gmcp_json_str (json, sizeof (json), "name", gmcp_char_name (ch), FALSE);
    gmcp_json_str (json, sizeof (json), "class", gmcp_class_name (ch), TRUE);
    gmcp_json_str (json, sizeof (json), "race", gmcp_race_name (ch), TRUE);
    gmcp_json_str (json, sizeof (json), "gender", gmcp_sex_name (ch->sex),
                   TRUE);
    gmcp_json_int (json, sizeof (json), "level", ch->level, TRUE);
    gmcp_strcat (json, sizeof (json), "}");
    gmcp_send (d, "Char.Base", json);
    d->gmcp->base_sent = TRUE;
}

static void
gmcp_send_room (DESCRIPTOR_DATA * d, CHAR_DATA * ch)
{
    char json[GMCP_JSON_SIZE];
    char exits[MAX_STRING_LENGTH];
    ROOM_INDEX_DATA *room;
    EXIT_DATA *pexit;
    const char *sector;
    int door;
    bool first = TRUE;

    if (d == NULL || d->gmcp == NULL || ch == NULL || ch->in_room == NULL)
        return;

    room = ch->in_room;
    exits[0] = '\0';
    gmcp_strcat (exits, sizeof (exits), "{");
    for (door = 0; door < 6; door++)
    {
        int dest;
        char one[64];

        pexit = room->exit[door];
        if (pexit == NULL)
            continue;
        if (pexit->u1.to_room != NULL)
            dest = pexit->u1.to_room->vnum;
        else if (pexit->u1.vnum > 0)
            dest = pexit->u1.vnum;
        else
            continue;
        sprintf (one, "%s\"%s\":%d", first ? "" : ",", gmcp_dirs[door], dest);
        gmcp_strcat (exits, sizeof (exits), one);
        first = FALSE;
    }
    gmcp_strcat (exits, sizeof (exits), "}");

    if (room->sector_type >= 0
        && room->sector_type < (int) (sizeof (gmcp_sectors) / sizeof (gmcp_sectors[0])))
        sector = gmcp_sectors[room->sector_type];
    else
        sector = "unknown";

    json[0] = '\0';
    gmcp_strcat (json, sizeof (json), "{");
    gmcp_json_int (json, sizeof (json), "num", room->vnum, FALSE);
    gmcp_json_str (json, sizeof (json), "name",
                   room->name ? room->name : "", TRUE);
    gmcp_json_str (json, sizeof (json), "area",
                   (room->area && room->area->name) ? room->area->name : "",
                   TRUE);
    gmcp_json_str (json, sizeof (json), "environment", sector, TRUE);
    gmcp_strcat (json, sizeof (json), ",\"exits\":");
    gmcp_strcat (json, sizeof (json), exits);
    gmcp_strcat (json, sizeof (json), "}");
    gmcp_send (d, "Room.Info", json);
    d->gmcp->last_room = room->vnum;
}

void
gmcp_room_info (CHAR_DATA * ch)
{
    if (ch == NULL || ch->desc == NULL)
        return;
    if (gmcp_body (ch->desc) != ch)
        return;
    gmcp_send_room (ch->desc, ch);
}

void
gmcp_snapshot (DESCRIPTOR_DATA * d)
{
    CHAR_DATA *ch = gmcp_body (d);

    if (ch == NULL)
        return;
    gmcp_send_base (d, ch);
    gmcp_send_status (d, ch);
    gmcp_send_vitals (d, ch);
    gmcp_send_room (d, ch);
}

void
gmcp_pulse (void)
{
    DESCRIPTOR_DATA *d;
    CHAR_DATA *ch;
    CHAR_DATA *opp;
    int tnl, opp_hp;
    bool vitals, status;

    for (d = descriptor_list; d != NULL; d = d->next)
    {
        ch = gmcp_body (d);
        if (ch == NULL)
            continue;

        vitals = (ch->hit != d->gmcp->last_hp
                  || ch->max_hit != d->gmcp->last_maxhp
                  || ch->mana != d->gmcp->last_mana
                  || ch->max_mana != d->gmcp->last_maxmana
                  || ch->move != d->gmcp->last_move
                  || ch->max_move != d->gmcp->last_maxmove);

        tnl = gmcp_tnl (ch);
        opp = ch->fighting;
        opp_hp = -1;
        if (opp != NULL && opp->max_hit > 0)
        {
            opp_hp = opp->hit * 100 / opp->max_hit;
            if (opp_hp < 0)
                opp_hp = 0;
            if (opp_hp > 100)
                opp_hp = 100;
        }

        status = (ch->gold != d->gmcp->last_gold
                  || ch->silver != d->gmcp->last_silver
                  || ch->exp != d->gmcp->last_exp
                  || tnl != d->gmcp->last_tnl
                  || ch->level != d->gmcp->last_level
                  || ch->alignment != d->gmcp->last_align
                  || ch->position != d->gmcp->last_pos
                  || opp != d->gmcp->last_fighting
                  || opp_hp != d->gmcp->last_opp_hp);

        if (vitals)
            gmcp_send_vitals (d, ch);
        if (status)
            gmcp_send_status (d, ch);
    }
}

/* --------- inbound Core.* --------- */

static void
gmcp_handle_hello (DESCRIPTOR_DATA * d, const char *json)
{
    char client[128], version[128];

    if (d == NULL || d->gmcp == NULL)
        return;
    if (gmcp_json_get_string (json, "client", client, sizeof (client)))
    {
        free (d->gmcp->client);
        d->gmcp->client = (char *) malloc (strlen (client) + 1);
        if (d->gmcp->client)
            strcpy (d->gmcp->client, client);
    }
    if (gmcp_json_get_string (json, "version", version, sizeof (version)))
    {
        free (d->gmcp->version);
        d->gmcp->version = (char *) malloc (strlen (version) + 1);
        if (d->gmcp->version)
            strcpy (d->gmcp->version, version);
    }
}

static void
gmcp_handle_supports_set (DESCRIPTOR_DATA * d, const char *json)
{
    if (d == NULL || d->gmcp == NULL)
        return;
    gmcp_clear_supports (d->gmcp);
    gmcp_foreach_string (json, gmcp_add_support, d->gmcp);
    d->gmcp->supports_set = TRUE;
    if (d->connected == CON_PLAYING)
        gmcp_snapshot (d);
}

static void
gmcp_handle_supports_add (DESCRIPTOR_DATA * d, const char *json)
{
    if (d == NULL || d->gmcp == NULL)
        return;
    gmcp_foreach_string (json, gmcp_add_support, d->gmcp);
    d->gmcp->supports_set = TRUE;
}

static void
gmcp_handle_supports_remove (DESCRIPTOR_DATA * d, const char *json)
{
    if (d == NULL || d->gmcp == NULL)
        return;
    gmcp_foreach_string (json, gmcp_remove_support, d->gmcp);
}

void
gmcp_handle_subneg (DESCRIPTOR_DATA * d, unsigned char *data, int length)
{
    unsigned char *buf;
    int i, o;
    char *space;
    char package[128];
    const char *payload;

    if (d == NULL || d->gmcp == NULL || data == NULL || length < 0)
        return;

    buf = (unsigned char *) malloc ((size_t) length + 1);
    if (buf == NULL)
        return;

    /* Unescape telnet IAC IAC. */
    o = 0;
    for (i = 0; i < length; i++)
    {
        if (data[i] == IAC && i + 1 < length && data[i + 1] == IAC)
        {
            buf[o++] = IAC;
            i++;
        }
        else
            buf[o++] = data[i];
    }
    buf[o] = '\0';

    space = strchr ((char *) buf, ' ');
    if (space == NULL)
    {
        /* Package with no body, e.g. a keepalive. */
        free (buf);
        return;
    }
    if ((size_t) (space - (char *) buf) >= sizeof (package))
    {
        free (buf);
        return;
    }
    memcpy (package, buf, (size_t) (space - (char *) buf));
    package[space - (char *) buf] = '\0';
    payload = space + 1;
    while (*payload == ' ')
        payload++;

    if (!str_cmp (package, "Core.Hello"))
        gmcp_handle_hello (d, payload);
    else if (!str_cmp (package, "Core.Supports.Set"))
        gmcp_handle_supports_set (d, payload);
    else if (!str_cmp (package, "Core.Supports.Add"))
        gmcp_handle_supports_add (d, payload);
    else if (!str_cmp (package, "Core.Supports.Remove"))
        gmcp_handle_supports_remove (d, payload);
    /* Other packages (Core.KeepAlive, client UI, ...) are ignored. */

    free (buf);
}
