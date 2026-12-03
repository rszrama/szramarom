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
