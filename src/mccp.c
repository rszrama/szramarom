/***************************************************************************
 *  MCCP v2 (COMPRESS2, telnet option 86) for SzramaRom.
 *
 *  On connect the server offers IAC WILL COMPRESS2.  When the client
 *  replies IAC DO COMPRESS2, the server sends IAC SB COMPRESS2 IAC SE
 *  and all subsequent output on that descriptor is zlib-deflated
 *  (Z_SYNC_FLUSH).  IAC DONT COMPRESS2 ends compression; later output
 *  is sent uncompressed.  MCCP v1 (option 85) is not implemented.
 *
 *  process_telnet() strips IAC sequences from the input buffer so that
 *  a later GMCP (option 201) handler can hook telnet_option() /
 *  telnet_subneg() without touching the command parser.  Password
 *  echo (IAC WILL/WONT ECHO) is left alone.
 ***************************************************************************/

#if defined(macintosh)
#include <types.h>
#else
#include <sys/types.h>
#include <sys/time.h>
#endif

#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>

#include "merc.h"
#include "interp.h"
#include "telnet.h"
#include "mccp.h"
#if defined(unix)
#include <zlib.h>
#endif

static void telnet_option args ((DESCRIPTOR_DATA * d, int command, int option));
static void telnet_subneg args ((DESCRIPTOR_DATA * d, int option,
                                 unsigned char *data, int length));
static void telnet_reply args ((DESCRIPTOR_DATA * d, int command, int option));

#if defined(unix)
static bool flush_compressed args ((DESCRIPTOR_DATA * d));
#endif

/*
 * Raw write, never compressed.  The macintosh console remaps fd 0 to 1
 * the way the original write_to_descriptor did.
 */
bool write_to_socket (int desc, const char *txt, int length)
{
    int iStart;
    int nWrite;
    int nBlock;

#if defined(macintosh) || defined(MSDOS)
    if (desc == 0)
        desc = 1;
#endif

    if (length <= 0)
        length = strlen (txt);

    for (iStart = 0; iStart < length; iStart += nWrite)
    {
        nBlock = UMIN (length - iStart, 4096);
        if ((nWrite = write (desc, txt + iStart, nBlock)) < 0)
        {
            perror ("Write_to_socket");
            return FALSE;
        }
    }

    return TRUE;
}

void offer_mccp (DESCRIPTOR_DATA * d)
{
#if defined(unix)
    static const unsigned char will[] = { IAC, WILL, TELOPT_COMPRESS2 };

    if (d == NULL)
        return;
    write_to_socket (d->descriptor, (const char *) will, 3);
#else
    (void) d;
#endif
}

#if defined(unix)
static bool flush_compressed (DESCRIPTOR_DATA * d)
{
    z_stream *s = (z_stream *) d->out_compress;
    int len;

    if (s == NULL || d->out_compress_buf == NULL)
        return TRUE;

    len = s->next_out - d->out_compress_buf;
    if (len <= 0)
        return TRUE;

    if (!write_to_socket (d->descriptor, (const char *) d->out_compress_buf,
                          len))
        return FALSE;

    s->next_out = d->out_compress_buf;
    s->avail_out = COMPRESS_BUF_SIZE;
    return TRUE;
}

bool write_compressed (DESCRIPTOR_DATA * d, const char *txt, int length)
{
    z_stream *s = (z_stream *) d->out_compress;
    int ret;

    if (s == NULL)
        return write_to_socket (d->descriptor, txt, length);

    if (length <= 0)
        length = strlen (txt);

    s->next_in = (Bytef *) txt;
    s->avail_in = (uInt) length;

    do
    {
        if (s->avail_out == 0 && !flush_compressed (d))
            return FALSE;

        ret = deflate (s, Z_SYNC_FLUSH);
        if (ret != Z_OK)
            return FALSE;
    }
    while (s->avail_in > 0 || s->avail_out == 0);

    return flush_compressed (d);
}
#endif /* unix */

bool start_mccp (DESCRIPTOR_DATA * d)
{
#if defined(unix)
    static const unsigned char start[] =
        { IAC, SB, TELOPT_COMPRESS2, IAC, SE };
    z_stream *s;
    unsigned char *buf;

    if (d == NULL)
        return FALSE;
    if (d->out_compress != NULL)
        return TRUE;

    /* The start sequence itself must go out uncompressed. */
    if (!write_to_socket (d->descriptor, (const char *) start, 5))
        return FALSE;

    s = (z_stream *) calloc (1, sizeof (*s));
    buf = (unsigned char *) malloc (COMPRESS_BUF_SIZE);
    if (s == NULL || buf == NULL)
    {
        free (s);
        free (buf);
        return FALSE;
    }

    s->zalloc = Z_NULL;
    s->zfree = Z_NULL;
    s->opaque = Z_NULL;

    if (deflateInit (s, Z_DEFAULT_COMPRESSION) != Z_OK)
    {
        free (s);
        free (buf);
        return FALSE;
    }

    s->next_out = buf;
    s->avail_out = COMPRESS_BUF_SIZE;
    d->out_compress = s;
    d->out_compress_buf = buf;
    return TRUE;
#else
    (void) d;
    return FALSE;
#endif
}

void end_mccp (DESCRIPTOR_DATA * d)
{
#if defined(unix)
    z_stream *s;
    int ret;

    if (d == NULL || d->out_compress == NULL)
        return;

    s = (z_stream *) d->out_compress;
    s->next_in = Z_NULL;
    s->avail_in = 0;

    do
    {
        if (s->avail_out == 0 && !flush_compressed (d))
            break;
        ret = deflate (s, Z_FINISH);
    }
    while (ret == Z_OK);

    flush_compressed (d);
    deflateEnd (s);
    free (s);
    free (d->out_compress_buf);
    d->out_compress = NULL;
    d->out_compress_buf = NULL;
#else
    (void) d;
#endif
}

void end_mccp_and_notify (DESCRIPTOR_DATA * d)
{
#if defined(unix)
    static const unsigned char wont[] = { IAC, WONT, TELOPT_COMPRESS2 };

    if (d == NULL)
        return;
    end_mccp (d);
    write_to_socket (d->descriptor, (const char *) wont, 3);
#else
    (void) d;
#endif
}

/*
 * Reply with a 3-byte telnet option command, going through the normal
 * write path so the bytes are compressed once MCCP is active.
 */
static void telnet_reply (DESCRIPTOR_DATA * d, int command, int option)
{
    unsigned char buf[3];

    buf[0] = IAC;
    buf[1] = (unsigned char) command;
    buf[2] = (unsigned char) option;
    write_to_descriptor (d, (char *) buf, 3);
}

/*
 * Handle WILL/WONT/DO/DONT.  Unknown options are declined so a client
 * does not wait forever.  TELOPT_GMCP is recognized but declined until
 * a handler is added here.
 */
static void telnet_option (DESCRIPTOR_DATA * d, int command, int option)
{
    switch (option)
    {
        case TELOPT_COMPRESS2:
            if (command == DO)
                start_mccp (d);
            else if (command == DONT)
                end_mccp (d);
            break;

        case TELOPT_COMPRESS:
            /* MCCP v1 is not implemented. */
            if (command == DO)
                telnet_reply (d, WONT, TELOPT_COMPRESS);
            else if (command == WILL)
                telnet_reply (d, DONT, TELOPT_COMPRESS);
            break;

        case TELOPT_ECHO:
            /* Password echo is already driven by echo_off_str / echo_on_str.
             * Do not start a negotiation loop. */
            break;

        case TELOPT_GMCP:
            /* Placeholder: decline until GMCP is implemented. */
            if (command == DO)
                telnet_reply (d, WONT, TELOPT_GMCP);
            else if (command == WILL)
                telnet_reply (d, DONT, TELOPT_GMCP);
            break;

        default:
            if (command == DO)
                telnet_reply (d, WONT, option);
            else if (command == WILL)
                telnet_reply (d, DONT, option);
            break;
    }
}

/* GMCP (and other) subnegotiations hook here later.  Ignored for now. */
static void telnet_subneg (DESCRIPTOR_DATA * d, int option,
                           unsigned char *data, int length)
{
    (void) d;
    (void) option;
    (void) data;
    (void) length;
}

/*
 * Walk d->inbuf, handle complete IAC sequences, and compact leftover
 * (non-IAC) bytes plus any incomplete sequence back into the buffer.
 * Safe to call when no full command line has arrived yet.
 */
void process_telnet (DESCRIPTOR_DATA * d)
{
    unsigned char *src;
    int n, r, w;

    if (d == NULL)
        return;

    src = (unsigned char *) d->inbuf;
    n = strlen (d->inbuf);
    r = 0;
    w = 0;

    while (r < n)
    {
        if (src[r] != IAC)
        {
            src[w++] = src[r++];
            continue;
        }

        /* Incomplete: IAC at end of buffer. */
        if (r + 1 >= n)
            break;

        if (src[r + 1] == IAC)
        {
            /* Escaped 0xFF as data. */
            src[w++] = IAC;
            r += 2;
            continue;
        }

        if (src[r + 1] == WILL || src[r + 1] == WONT
            || src[r + 1] == DO || src[r + 1] == DONT)
        {
            if (r + 2 >= n)
                break;
            telnet_option (d, src[r + 1], src[r + 2]);
            r += 3;
            continue;
        }

        if (src[r + 1] == SB)
        {
            int opt, k, found;

            if (r + 2 >= n)
                break;
            opt = src[r + 2];
            k = r + 3;
            found = 0;
            while (k + 1 < n)
            {
                if (src[k] == IAC && src[k + 1] == SE)
                {
                    found = 1;
                    break;
                }
                if (src[k] == IAC && src[k + 1] == IAC)
                {
                    k += 2;
                    continue;
                }
                k++;
            }
            if (!found)
                break;
            telnet_subneg (d, opt, src + r + 3, k - (r + 3));
            r = k + 2;
            continue;
        }

        /* Other two-byte commands (NOP, GA, AYT, ...). */
        r += 2;
    }

    if (r < n)
    {
        while (r < n)
            src[w++] = src[r++];
    }
    src[w] = '\0';
}

void do_compress (CHAR_DATA * ch, char *argument)
{
    char arg[MAX_INPUT_LENGTH];

    if (ch == NULL || ch->desc == NULL)
    {
        send_to_char ("You have no descriptor to compress.\n\r", ch);
        return;
    }

    one_argument (argument, arg);

    if (arg[0] == '\0')
    {
        if (ch->desc->out_compress != NULL)
            send_to_char ("MCCP v2 compression is on.\n\r", ch);
        else
            send_to_char ("MCCP v2 compression is off.\n\r", ch);
        return;
    }

    if (!str_cmp (arg, "on"))
    {
        if (ch->desc->out_compress != NULL)
        {
            send_to_char ("Compression is already on.\n\r", ch);
            return;
        }
        offer_mccp (ch->desc);
        send_to_char ("Offering MCCP v2 compression to your client.\n\r",
                      ch);
        return;
    }

    if (!str_cmp (arg, "off"))
    {
        if (ch->desc->out_compress == NULL)
        {
            send_to_char ("Compression is already off.\n\r", ch);
            return;
        }
        end_mccp_and_notify (ch->desc);
        send_to_char ("MCCP v2 compression is now off.\n\r", ch);
        return;
    }

    send_to_char ("Syntax: compress [on|off]\n\r", ch);
}
