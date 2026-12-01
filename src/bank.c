/***************************************************************************
 *  Bank command: deposit, withdraw, and check gold at an ACT_BANKER mob.  *
 *  Stock Midgaard uses Otho the moneychanger (mob 3162, room 3334).       *
 ***************************************************************************/

#include <sys/types.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include "merc.h"
#include "interp.h"

/* Stay under signed 32-bit so pfile fread_number cannot overflow. */
#define BANK_GOLD_MAX  2000000000L

static CHAR_DATA *
find_banker (CHAR_DATA * ch)
{
    CHAR_DATA *banker;

    if (ch == NULL || ch->in_room == NULL)
        return NULL;

    for (banker = ch->in_room->people; banker != NULL;
         banker = banker->next_in_room)
    {
        if (IS_NPC (banker) && IS_SET (banker->act, ACT_BANKER))
            return banker;
    }

    return NULL;
}

static void
bank_usage (CHAR_DATA * ch)
{
    send_to_char
        ("BANK commands: BALANCE, DEPOSIT <amount> GOLD, WITHDRAW <amount> GOLD.\n\r",
         ch);
    send_to_char
        ("You may use ALL in place of an amount.  For more information, type 'HELP BANK'.\n\r",
         ch);
}

/* Parse a positive gold amount, or "all".  Returns FALSE after sending usage. */
static bool
bank_parse_amount (CHAR_DATA * ch, const char *arg_amount,
                   const char *arg_unit, const char *verb, bool * all,
                   long *amount)
{
    char *end;
    long value;

    if (arg_amount[0] == '\0')
    {
        bank_usage (ch);
        return FALSE;
    }

    if (arg_unit[0] == '\0' || str_cmp (arg_unit, "gold"))
    {
        send_to_char ("Please specify the amount in gold, for example:\n\r",
                      ch);
        printf_to_char (ch, "  bank %s 50 gold\n\r  bank %s all gold\n\r",
                        verb, verb);
        return FALSE;
    }

    if (!str_cmp (arg_amount, "all"))
    {
        *all = TRUE;
        *amount = 0;
        return TRUE;
    }

    errno = 0;
    value = strtol (arg_amount, &end, 10);
    if (end == arg_amount || *end != '\0' || errno == ERANGE)
    {
        send_to_char ("Please enter a whole number of gold coins.\n\r", ch);
        return FALSE;
    }

    if (value <= 0)
    {
        send_to_char ("You must specify a positive amount of gold.\n\r", ch);
        return FALSE;
    }

    *all = FALSE;
    *amount = value;
    return TRUE;
}

static void
bank_report_coins (CHAR_DATA * ch)
{
    printf_to_char (ch,
                    "You have %ld gold in the bank and are carrying %ld gold.\n\r",
                    ch->pcdata->bank_gold, ch->gold);
}

void
do_bank (CHAR_DATA * ch, char *argument)
{
    CHAR_DATA *banker;
    char arg1[MAX_INPUT_LENGTH];
    char arg2[MAX_INPUT_LENGTH];
    char arg3[MAX_INPUT_LENGTH];
    long amount;
    bool all;

    argument = one_argument (argument, arg1);
    argument = one_argument (argument, arg2);
    one_argument (argument, arg3);

    if (IS_NPC (ch) || ch->pcdata == NULL)
    {
        send_to_char ("NPCs can't bank.\n\r", ch);
        return;
    }

    banker = find_banker (ch);
    if (banker == NULL)
    {
        send_to_char ("You need to be at a bank to do that.\n\r", ch);
        return;
    }

    if (banker->fighting != NULL)
    {
        send_to_char ("Wait until the fighting stops.\n\r", ch);
        return;
    }

    if (arg1[0] == '\0')
    {
        bank_usage (ch);
        return;
    }

    if (!str_prefix (arg1, "balance"))
    {
        if (arg2[0] != '\0')
        {
            bank_usage (ch);
            return;
        }

        act ("$N consults his ledger.", ch, NULL, banker, TO_CHAR);
        act ("$N consults his ledger for $n.", ch, NULL, banker, TO_ROOM);
        bank_report_coins (ch);
        return;
    }

    if (!str_prefix (arg1, "deposit"))
    {
        if (!bank_parse_amount (ch, arg2, arg3, "deposit", &all, &amount))
            return;

        if (all)
            amount = ch->gold;

        if (amount <= 0)
        {
            send_to_char ("You have no gold to deposit.\n\r", ch);
            return;
        }

        if (amount > ch->gold)
        {
            act ("$N shakes his head.  'You don't have that much gold on you.'",
                 ch, NULL, banker, TO_CHAR);
            return;
        }

        if (ch->pcdata->bank_gold > BANK_GOLD_MAX - amount)
        {
            act ("$N holds up a plump hand.  'I can't keep that much for you.'",
                 ch, NULL, banker, TO_CHAR);
            return;
        }

        ch->gold -= amount;
        ch->pcdata->bank_gold += amount;

        act ("$N counts your coins carefully and stows them in a strongbox.",
             ch, NULL, banker, TO_CHAR);
        act ("$N counts $n's coins carefully and stows them in a strongbox.",
             ch, NULL, banker, TO_ROOM);
        printf_to_char (ch, "You deposit %ld gold.\n\r", amount);
        bank_report_coins (ch);
        return;
    }

    if (!str_prefix (arg1, "withdraw"))
    {
        if (!bank_parse_amount (ch, arg2, arg3, "withdraw", &all, &amount))
            return;

        if (all)
            amount = ch->pcdata->bank_gold;

        if (amount <= 0)
        {
            send_to_char ("You have no gold in the bank to withdraw.\n\r", ch);
            return;
        }

        if (amount > ch->pcdata->bank_gold)
        {
            act ("$N shakes his head.  'You don't have that much on deposit.'",
                 ch, NULL, banker, TO_CHAR);
            return;
        }

        if (ch->gold > BANK_GOLD_MAX - amount)
        {
            act ("$N frowns.  'You couldn't possibly carry that much gold.'",
                 ch, NULL, banker, TO_CHAR);
            return;
        }

        /* Gold weighs 2/5 weight-unit per coin (25 coins to the pound). */
        if (ch->carry_weight + ch->silver / 10
            + (ch->gold + amount) * 2 / 5 > can_carry_w (ch))
        {
            act ("$N eyes your overstuffed packs.  'You couldn't carry that much gold.'",
                 ch, NULL, banker, TO_CHAR);
            return;
        }

        ch->pcdata->bank_gold -= amount;
        ch->gold += amount;

        act ("$N unlocks a strongbox and counts out your gold.",
             ch, NULL, banker, TO_CHAR);
        act ("$N unlocks a strongbox and counts out gold for $n.",
             ch, NULL, banker, TO_ROOM);
        printf_to_char (ch, "You withdraw %ld gold.\n\r", amount);
        bank_report_coins (ch);
        return;
    }

    bank_usage (ch);
}
