/***************************************************************************
 *  File: socket.c -- object sockets (patches, runestones, charms, resin). *
 *                                                                         *
 *  A socket is an opening on an item.  How many sockets the item has      *
 *  is set on the prototype (area 'S <type> <count>' and oedit             *
 *  addsocket / remsocket).  Socketable items slotted into those           *
 *  sockets are ITEM_SOCKETABLE objects kept on a separate                 *
 *  obj->socketed list, not contains.                                      *
 ***************************************************************************/

#if defined(macintosh)
#include <types.h>
#else
#include <sys/types.h>
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "merc.h"
#include "interp.h"

static SOCKET_DEF *socket_def_free;

static const struct
{
    const char *name;
    int type;
} socket_type_table[] = {
    {"patch", SOCKET_PATCH},
    {"runestone", SOCKET_RUNESTONE},
    {"charm", SOCKET_CHARM},
    {"resin", SOCKET_RESIN},
    {NULL, SOCKET_NONE}
};

int
socket_type_lookup (const char *name)
{
    int i;

    if (name == NULL || name[0] == '\0')
        return SOCKET_NONE;

    for (i = 0; socket_type_table[i].name != NULL; i++)
    {
        if (!str_cmp (name, socket_type_table[i].name))
            return socket_type_table[i].type;
    }

    return SOCKET_NONE;
}

const char *
socket_type_name (int type)
{
    int i;

    for (i = 0; socket_type_table[i].name != NULL; i++)
    {
        if (socket_type_table[i].type == type)
            return socket_type_table[i].name;
    }

    return "none";
}

bool
item_may_have_sockets (int item_type)
{
    switch (item_type)
    {
        case ITEM_ARMOR:
        case ITEM_WEAPON:
        case ITEM_JEWELRY:
        case ITEM_CLOTHING:
        case ITEM_LIGHT:
        case ITEM_FURNITURE:
            return TRUE;
        default:
            return FALSE;
    }
}

int
socket_capacity (OBJ_INDEX_DATA * pObj, int type)
{
    SOCKET_DEF *sd;

    if (pObj == NULL)
        return 0;

    for (sd = pObj->sockets; sd != NULL; sd = sd->next)
    {
        if (sd->type == type)
            return sd->count;
    }

    return 0;
}

SOCKET_DEF *
new_socket_def (void)
{
    SOCKET_DEF *sd;

    if (socket_def_free == NULL)
        sd = alloc_perm (sizeof (*sd));
    else
    {
        sd = socket_def_free;
        socket_def_free = socket_def_free->next;
    }

    sd->next = NULL;
    sd->type = SOCKET_NONE;
    sd->count = 0;
    return sd;
}

void
free_socket_def (SOCKET_DEF * sd)
{
    if (sd == NULL)
        return;

    sd->next = socket_def_free;
    socket_def_free = sd;
}

void
add_socket_def (OBJ_INDEX_DATA * pObj, int type, int count)
{
    SOCKET_DEF *sd;

    if (pObj == NULL || type <= SOCKET_NONE || count <= 0)
        return;

    for (sd = pObj->sockets; sd != NULL; sd = sd->next)
    {
        if (sd->type == type)
        {
            sd->count = count;
            return;
        }
    }

    sd = new_socket_def ();
    sd->type = type;
    sd->count = count;
    sd->next = pObj->sockets;
    pObj->sockets = sd;
}

bool
remove_socket_def (OBJ_INDEX_DATA * pObj, int type)
{
    SOCKET_DEF *sd, *prev;

    if (pObj == NULL)
        return FALSE;

    prev = NULL;
    for (sd = pObj->sockets; sd != NULL; sd = sd->next)
    {
        if (sd->type == type)
        {
            if (prev == NULL)
                pObj->sockets = sd->next;
            else
                prev->next = sd->next;
            free_socket_def (sd);
            return TRUE;
        }
        prev = sd;
    }

    return FALSE;
}

void
show_socket_defs (CHAR_DATA * ch, OBJ_INDEX_DATA * pObj)
{
    SOCKET_DEF *sd;
    char buf[MAX_STRING_LENGTH];
    bool found = FALSE;

    if (ch == NULL || pObj == NULL)
        return;

    for (sd = pObj->sockets; sd != NULL; sd = sd->next)
    {
        if (!found)
        {
            send_to_char ("Sockets:     ", ch);
            found = TRUE;
        }
        else
            send_to_char ("             ", ch);
        sprintf (buf, "%s x %d\n\r", socket_type_name (sd->type), sd->count);
        send_to_char (buf, ch);
    }
}

static void apply_socket_child (CHAR_DATA * ch, OBJ_DATA * child, bool fAdd);

int
socket_used_count (OBJ_DATA * obj, int type)
{
    OBJ_DATA *child;
    int count = 0;

    if (obj == NULL)
        return 0;

    for (child = obj->socketed; child != NULL; child = child->socketed_next)
    {
        if (child->item_type == ITEM_SOCKETABLE && child->value[0] == type)
            count++;
    }

    return count;
}

int
count_socketed (OBJ_INDEX_DATA * pObjIndex, OBJ_DATA * host)
{
    OBJ_DATA *child;
    int count = 0;

    if (host == NULL || pObjIndex == NULL)
        return 0;

    for (child = host->socketed; child != NULL; child = child->socketed_next)
    {
        if (child->pIndexData == pObjIndex)
            count++;
    }

    return count;
}

/*
 * Slot a socketable item into another item's socketed list.  The
 * socketable must already have been removed from the character, room, or
 * container so that carry counts are not doubled.  Its weight is then
 * added back to the person carrying the item with sockets (no
 * WEIGHT_MULT).  A slotted socketable does not add to carry_number.
 */
void
obj_to_socketed (OBJ_DATA * child, OBJ_DATA * host)
{
    CHAR_DATA *ch;

    if (child == NULL || host == NULL)
    {
        bug ("Obj_to_socketed: NULL object.", 0);
        return;
    }

    if (child->carried_by != NULL)
        obj_from_char (child);
    else if (child->in_room != NULL)
        obj_from_room (child);
    else if (child->in_obj != NULL)
        obj_from_obj (child);
    else if (child->socketed_in != NULL)
        obj_from_socketed (child);

    child->socketed_next = host->socketed;
    host->socketed = child;
    child->socketed_in = host;
    child->is_socketed = TRUE;
    child->in_obj = NULL;
    child->in_room = NULL;
    child->carried_by = NULL;
    child->next_content = NULL;
    child->wear_loc = WEAR_NONE;

    if ((ch = host->carried_by) != NULL)
    {
        ch->carry_weight += get_obj_weight (child);
        if (host->wear_loc != WEAR_NONE && host->item_type != ITEM_FURNITURE)
            apply_socket_child (ch, child, TRUE);
    }
}

void
obj_from_socketed (OBJ_DATA * child)
{
    OBJ_DATA *host;
    OBJ_DATA *prev;
    CHAR_DATA *ch;

    if (child == NULL || (host = child->socketed_in) == NULL)
    {
        bug ("Obj_from_socketed: not socketed.", 0);
        return;
    }

    if ((ch = host->carried_by) != NULL)
    {
        if (host->wear_loc != WEAR_NONE && host->item_type != ITEM_FURNITURE)
            apply_socket_child (ch, child, FALSE);
        ch->carry_weight -= get_obj_weight (child);
    }

    if (host->socketed == child)
        host->socketed = child->socketed_next;
    else
    {
        for (prev = host->socketed; prev != NULL; prev = prev->socketed_next)
        {
            if (prev->socketed_next == child)
            {
                prev->socketed_next = child->socketed_next;
                break;
            }
        }

        if (prev == NULL)
            bug ("Obj_from_socketed: socketable not in list.", 0);
    }

    child->socketed_next = NULL;
    child->socketed_in = NULL;
    child->is_socketed = FALSE;
}

bool
is_quest_object (CHAR_DATA * ch, OBJ_DATA * obj)
{
    if (ch == NULL || obj == NULL || obj->pIndexData == NULL)
        return FALSE;
    if (IS_NPC (ch) || ch->questobj <= 0)
        return FALSE;
    return (obj->pIndexData->vnum == ch->questobj);
}

static OBJ_DATA *
get_socket_host (CHAR_DATA * ch, char *argument)
{
    OBJ_DATA *obj;

    if ((obj = get_obj_carry (ch, argument, ch)) != NULL)
        return obj;

    if ((obj = get_obj_wear (ch, argument)) != NULL)
        return obj;

    if (ch->in_room != NULL)
    {
        obj = get_obj_list (ch, argument, ch->in_room->contents);
        if (obj != NULL && obj->item_type == ITEM_FURNITURE)
            return obj;
    }

    return NULL;
}

static OBJ_DATA *
get_socketed_child (CHAR_DATA * ch, OBJ_DATA * host, char *argument)
{
    char arg[MAX_INPUT_LENGTH];
    OBJ_DATA *obj;
    int number, count;

    number = number_argument (argument, arg);
    count = 0;
    for (obj = host->socketed; obj != NULL; obj = obj->socketed_next)
    {
        if (can_see_obj (ch, obj) && is_name (arg, obj->name))
        {
            if (++count == number)
                return obj;
        }
    }

    return NULL;
}

static OBJ_DATA *
find_socketed_child (CHAR_DATA * ch, char *argument, OBJ_DATA ** phost)
{
    OBJ_DATA *host, *child;

    *phost = NULL;

    for (host = ch->carrying; host != NULL; host = host->next_content)
    {
        child = get_socketed_child (ch, host, argument);
        if (child != NULL)
        {
            *phost = host;
            return child;
        }
    }

    if (ch->in_room != NULL)
    {
        for (host = ch->in_room->contents; host != NULL;
             host = host->next_content)
        {
            if (host->item_type != ITEM_FURNITURE)
                continue;
            child = get_socketed_child (ch, host, argument);
            if (child != NULL)
            {
                *phost = host;
                return child;
            }
        }
    }

    return NULL;
}

void
do_attach (CHAR_DATA * ch, char *argument)
{
    char arg1[MAX_INPUT_LENGTH];
    char arg2[MAX_INPUT_LENGTH];
    OBJ_DATA *child, *host;
    int typ, used, cap;
    char buf[MAX_STRING_LENGTH];

    argument = one_argument (argument, arg1);
    argument = one_argument (argument, arg2);

    if (!str_cmp (arg2, "to") || !str_cmp (arg2, "on"))
        argument = one_argument (argument, arg2);

    if (arg1[0] == '\0' || arg2[0] == '\0')
    {
        send_to_char ("Attach what to what?\n\r", ch);
        return;
    }

    if ((child = get_obj_carry (ch, arg1, ch)) == NULL)
    {
        send_to_char ("You do not have that item.\n\r", ch);
        return;
    }

    if ((host = get_socket_host (ch, arg2)) == NULL)
    {
        act ("You do not have $T.", ch, NULL, arg2, TO_CHAR);
        return;
    }

    if (child == host)
    {
        send_to_char ("You cannot slot an item into itself.\n\r", ch);
        return;
    }

    if (child->item_type != ITEM_SOCKETABLE)
    {
        send_to_char ("Only patches, runestones, charms, and resin can be slotted into sockets.\n\r", ch);
        return;
    }

    if (!item_may_have_sockets (host->item_type))
    {
        send_to_char ("Only armor, weapons, jewelry, clothing, lights, and furniture may have sockets.\n\r", ch);
        return;
    }

    if (host->is_socketed || child->is_socketed)
    {
        send_to_char ("You cannot slot an item that already has sockets, or an item that is already slotted.\n\r", ch);
        return;
    }

    typ = child->value[0];
    if (typ <= SOCKET_NONE)
    {
        send_to_char ("That item has no socket type.\n\r", ch);
        return;
    }

    cap = socket_capacity (host->pIndexData, typ);
    if (cap <= 0)
    {
        sprintf (buf, "%s has no %s sockets.\n\r",
                 host->short_descr, socket_type_name (typ));
        buf[0] = UPPER (buf[0]);
        send_to_char (buf, ch);
        return;
    }

    used = socket_used_count (host, typ);
    if (used >= cap)
    {
        sprintf (buf, "There is no free %s socket on %s.\n\r",
                 socket_type_name (typ), host->short_descr);
        send_to_char (buf, ch);
        return;
    }

    if (!can_drop_obj (ch, child))
    {
        send_to_char ("You can't let go of it.\n\r", ch);
        return;
    }

    if (child->level > ch->level)
    {
        send_to_char ("You are not powerful enough to use that.\n\r", ch);
        return;
    }

    if (child->level > host->level + 5)
    {
        send_to_char ("That is too powerful for the item with the sockets.\n\r", ch);
        return;
    }

    if (is_quest_object (ch, child) || is_quest_object (ch, host))
    {
        send_to_char ("You cannot use the current quest object that way.\n\r", ch);
        return;
    }

    obj_to_socketed (child, host);
    act ("You slot $p into a socket on $P.", ch, child, host, TO_CHAR);
    act ("$n slots $p into a socket on $P.", ch, child, host, TO_ROOM);
}

void
do_detach (CHAR_DATA * ch, char *argument)
{
    char arg1[MAX_INPUT_LENGTH];
    char arg2[MAX_INPUT_LENGTH];
    OBJ_DATA *child, *host;

    argument = one_argument (argument, arg1);
    argument = one_argument (argument, arg2);

    if (!str_cmp (arg2, "from"))
        argument = one_argument (argument, arg2);

    if (arg1[0] == '\0')
    {
        send_to_char ("Detach what?\n\r", ch);
        return;
    }

    if (arg2[0] != '\0')
    {
        if ((host = get_socket_host (ch, arg2)) == NULL)
        {
            act ("You do not have $T.", ch, NULL, arg2, TO_CHAR);
            return;
        }
        child = get_socketed_child (ch, host, arg1);
        if (child == NULL)
        {
            act ("You see nothing like that slotted into $P.", ch, NULL, host,
                 TO_CHAR);
            return;
        }
    }
    else
    {
        child = find_socketed_child (ch, arg1, &host);
        if (child == NULL)
        {
            send_to_char ("You see nothing like that slotted into a socket.\n\r", ch);
            return;
        }
    }

    obj_from_socketed (child);
    obj_to_char (child, ch);
    act ("You detach $p from a socket on $P.", ch, child, host, TO_CHAR);
    act ("$n detaches $p from a socket on $P.", ch, child, host, TO_ROOM);
}

/*
 * Apply or remove one socketable item's affects on a character,
 * respecting that item's own enchanted flag.  Affects are never copied
 * onto the item with the sockets.
 */
static void
apply_socket_child (CHAR_DATA * ch, OBJ_DATA * child, bool fAdd)
{
    AFFECT_DATA *paf;
    AFFECT_DATA *lpaf;
    AFFECT_DATA *lpaf_next;

    if (ch == NULL || child == NULL)
        return;

    if (fAdd)
    {
        if (!child->enchanted)
        {
            for (paf = child->pIndexData->affected; paf != NULL; paf = paf->next)
            {
                if (paf->location != APPLY_SPELL_AFFECT)
                    affect_modify (ch, paf, TRUE);
            }
        }
        for (paf = child->affected; paf != NULL; paf = paf->next)
        {
            if (paf->location == APPLY_SPELL_AFFECT)
                affect_to_char (ch, paf);
            else
                affect_modify (ch, paf, TRUE);
        }
        return;
    }

    if (!child->enchanted)
    {
        for (paf = child->pIndexData->affected; paf != NULL; paf = paf->next)
        {
            if (paf->location == APPLY_SPELL_AFFECT)
            {
                for (lpaf = ch->affected; lpaf != NULL; lpaf = lpaf_next)
                {
                    lpaf_next = lpaf->next;
                    if ((lpaf->type == paf->type) &&
                        (lpaf->level == paf->level) &&
                        (lpaf->location == APPLY_SPELL_AFFECT))
                    {
                        affect_remove (ch, lpaf);
                        lpaf_next = NULL;
                    }
                }
            }
            else
            {
                affect_modify (ch, paf, FALSE);
                affect_check (ch, paf->where, paf->bitvector);
            }
        }
    }

    for (paf = child->affected; paf != NULL; paf = paf->next)
    {
        if (paf->location == APPLY_SPELL_AFFECT)
        {
            for (lpaf = ch->affected; lpaf != NULL; lpaf = lpaf_next)
            {
                lpaf_next = lpaf->next;
                if ((lpaf->type == paf->type) &&
                    (lpaf->level == paf->level) &&
                    (lpaf->location == APPLY_SPELL_AFFECT))
                {
                    affect_remove (ch, lpaf);
                    lpaf_next = NULL;
                }
            }
        }
        else
        {
            affect_modify (ch, paf, FALSE);
            affect_check (ch, paf->where, paf->bitvector);
        }
    }
}

void
apply_socketed_affects (CHAR_DATA * ch, OBJ_DATA * host, bool fAdd)
{
    OBJ_DATA *child;

    if (ch == NULL || host == NULL)
        return;

    /* Items slotted into furniture sockets boost regen for whoever is
     * on the furniture rather than applying through equip.
     * See furniture_regen_rate(). */
    if (host->item_type == ITEM_FURNITURE)
        return;

    /* Items slotted into a light's sockets apply to the person
     * equipping the light, like other gear.  Resin area (room) effects
     * are a future extension. */
    for (child = host->socketed; child != NULL; child = child->socketed_next)
        apply_socket_child (ch, child, fAdd);
}

static int
socket_apply_sum (OBJ_DATA * host, int location)
{
    OBJ_DATA *child;
    AFFECT_DATA *paf;
    int bonus = 0;

    if (host == NULL)
        return 0;

    for (child = host->socketed; child != NULL; child = child->socketed_next)
    {
        if (!child->enchanted)
        {
            for (paf = child->pIndexData->affected; paf != NULL;
                 paf = paf->next)
            {
                if (paf->location == location)
                    bonus += paf->modifier;
            }
        }
        for (paf = child->affected; paf != NULL; paf = paf->next)
        {
            if (paf->location == location)
                bonus += paf->modifier;
        }
    }

    return bonus;
}

/*
 * Furniture regen: APPLY_HIT / APPLY_MANA / APPLY_MOVE on items slotted
 * into the furniture's sockets add as percentage points to its heal/mana
 * rates.
 *
 * hit_gain  uses value[3] + sum(APPLY_HIT)
 * mana_gain uses value[4] + sum(APPLY_MANA)
 * move_gain uses value[3] + sum(APPLY_HIT) + sum(APPLY_MOVE)
 *
 * Example: a bed with heal rate 100 and a +25 hit patch yields 125% hit
 * (and movement) regen while resting or sleeping on it.
 */
int
furniture_regen_rate (OBJ_DATA * furn, int apply_loc, int base)
{
    if (furn == NULL || furn->item_type != ITEM_FURNITURE)
        return base;

    if (apply_loc == APPLY_MOVE)
        return base + socket_apply_sum (furn, APPLY_HIT)
            + socket_apply_sum (furn, APPLY_MOVE);

    return base + socket_apply_sum (furn, apply_loc);
}

static void
show_socket_affects (CHAR_DATA * ch, OBJ_DATA * child)
{
    AFFECT_DATA *paf;
    char buf[MAX_STRING_LENGTH];

    if (!child->enchanted)
    {
        for (paf = child->pIndexData->affected; paf != NULL; paf = paf->next)
        {
            if (paf->location != APPLY_NONE && paf->modifier != 0)
            {
                sprintf (buf, "      Affects %s by %d.\n\r",
                         affect_loc_name (paf->location), paf->modifier);
                send_to_char (buf, ch);
            }
        }
    }

    for (paf = child->affected; paf != NULL; paf = paf->next)
    {
        if (paf->location != APPLY_NONE && paf->modifier != 0)
        {
            sprintf (buf, "      Affects %s by %d.\n\r",
                     affect_loc_name (paf->location), paf->modifier);
            send_to_char (buf, ch);
        }
    }
}

void
show_socketed (CHAR_DATA * ch, OBJ_DATA * obj, bool show_affects)
{
    SOCKET_DEF *sd;
    OBJ_DATA *child;
    char buf[MAX_STRING_LENGTH];
    int used, cap, empty, i;
    bool header = FALSE;

    if (ch == NULL || obj == NULL || obj->pIndexData == NULL)
        return;

    if (obj->pIndexData->sockets == NULL && obj->socketed == NULL)
        return;

    for (sd = obj->pIndexData->sockets; sd != NULL; sd = sd->next)
    {
        if (!header)
        {
            send_to_char ("Sockets:\n\r", ch);
            header = TRUE;
        }
        cap = sd->count;
        used = socket_used_count (obj, sd->type);
        sprintf (buf, "  %s: %d/%d\n\r", socket_type_name (sd->type), used,
                 cap);
        send_to_char (buf, ch);

        for (child = obj->socketed; child != NULL; child = child->socketed_next)
        {
            if (child->item_type != ITEM_SOCKETABLE
                || child->value[0] != sd->type)
                continue;
            sprintf (buf, "    %s\n\r",
                     can_see_obj (ch, child) ? child->short_descr :
                     "something");
            send_to_char (buf, ch);
            if (show_affects)
                show_socket_affects (ch, child);
        }

        empty = cap - used;
        for (i = 0; i < empty; i++)
            send_to_char ("    (empty)\n\r", ch);
    }
}

