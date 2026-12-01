/***************************************************************************
 *  MCCP v2 (telnet option 86) and a small telnet-option handler.
 *  GMCP (option 201) is recognized so it can plug in later, but is not
 *  implemented here.
 ***************************************************************************/

#ifndef MCCP_H
#define MCCP_H

#define COMPRESS_BUF_SIZE 4096

/* Offer IAC WILL COMPRESS2 on a new (or recovered) connection. */
void offer_mccp args ((DESCRIPTOR_DATA * d));

/* Start deflate after IAC SB COMPRESS2 IAC SE; end and free the stream. */
bool start_mccp args ((DESCRIPTOR_DATA * d));
void end_mccp args ((DESCRIPTOR_DATA * d));
/* End compression and send IAC WONT COMPRESS2 (copyover / compress off). */
void end_mccp_and_notify args ((DESCRIPTOR_DATA * d));

#if defined(unix)
bool write_compressed args ((DESCRIPTOR_DATA * d, const char *txt, int length));
#endif

/* Strip and handle telnet IAC sequences in d->inbuf. */
void process_telnet args ((DESCRIPTOR_DATA * d));

/* Raw, uncompressed write to a socket (used before a DESCRIPTOR_DATA
 * exists, and to send the MCCP start/stop sequences themselves). */
bool write_to_socket args ((int desc, const char *txt, int length));

#endif /* MCCP_H */
