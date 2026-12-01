/***************************************************************************
 *  GMCP (telnet option 201) for SzramaRom.
 ***************************************************************************/

#ifndef GMCP_H
#define GMCP_H

struct gmcp_data;

void offer_gmcp args ((DESCRIPTOR_DATA * d));
void end_gmcp args ((DESCRIPTOR_DATA * d));
void end_gmcp_and_notify args ((DESCRIPTOR_DATA * d));

/* Called from telnet_option / telnet_subneg when the option is GMCP. */
void gmcp_handle_option args ((DESCRIPTOR_DATA * d, int command));
void gmcp_handle_subneg args ((DESCRIPTOR_DATA * d, unsigned char *data,
                               int length));

/* Room.Info after a move; also used for a player-typed look. */
void gmcp_room_info args ((CHAR_DATA * ch));

/* Char.Base, Status, Vitals, and Room.Info (login, copyover, switch). */
void gmcp_snapshot args ((DESCRIPTOR_DATA * d));

/* Once per pulse: send Char.Vitals / Char.Status only when values changed. */
void gmcp_pulse args ((void));

#endif /* GMCP_H */
