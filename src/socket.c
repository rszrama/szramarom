/***************************************************************************
 *  File: socket.c -- object sockets (patches, runestones, charms, resin). *
 *                                                                         *
 *  Slot capacity lives on the prototype (area 'S <type> <count>' and      *
 *  oedit addsocket / remsocket).  Attached children are ITEM_SOCKET       *
 *  objects kept on a separate obj->socketed list, not contains.           *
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
item_is_socket_host_type (int item_type)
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

int
socket_used_count (OBJ_DATA * obj, int type)
{
    OBJ_DATA *child;
    int count = 0;

    if (obj == NULL)
        return 0;

    for (child = obj->socketed; child != NULL; child = child->socketed_next)
    {
        if (child->item_type == ITEM_SOCKET && child->value[0] == type)
            count++;
    }

    return count;
}

/*
 * Link a child onto a host's socketed list.  The child must already have
 * been removed from the character, room, or container so that carry
 * counts are not doubled.  Child weight is then added back to the person
 * carrying the host (no WEIGHT_MULT).  An attached child does not add to
 * carry_number.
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
    else if (child->is_socketed)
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
        ch->carry_weight += get_obj_weight (child);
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
        ch->carry_weight -= get_obj_weight (child);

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
            bug ("Obj_from_socketed: child not in list.", 0);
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
        send_to_char ("You cannot attach an item to itself.\n\r", ch);
        return;
    }

    if (child->item_type != ITEM_SOCKET)
    {
        send_to_char ("Only patches, runestones, charms, and resin can be attached.\n\r", ch);
        return;
    }

    if (!item_is_socket_host_type (host->item_type))
    {
        send_to_char ("You can only attach things to armor, weapons, jewelry, clothing, lights, and furniture.\n\r", ch);
        return;
    }

    if (host->is_socketed || child->is_socketed)
    {
        send_to_char ("You cannot nest socketed items.\n\r", ch);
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
        send_to_char ("That is too powerful for the host item.\n\r", ch);
        return;
    }

    if (is_quest_object (ch, child) || is_quest_object (ch, host))
    {
        send_to_char ("You cannot use the current quest object that way.\n\r", ch);
        return;
    }

    obj_to_socketed (child, host);
    act ("You attach $p to $P.", ch, child, host, TO_CHAR);
    act ("$n attaches $p to $P.", ch, child, host, TO_ROOM);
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
            act ("You see nothing like that attached to $P.", ch, NULL, host,
                 TO_CHAR);
            return;
        }
    }
    else
    {
        child = find_socketed_child (ch, arg1, &host);
        if (child == NULL)
        {
            send_to_char ("You see nothing like that attached.\n\r", ch);
            return;
        }
    }

    obj_from_socketed (child);
    obj_to_char (child, ch);
    act ("You detach $p from $P.", ch, child, host, TO_CHAR);
    act ("$n detaches $p from $P.", ch, child, host, TO_ROOM);
}
