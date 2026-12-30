/* SPDX-License-Identifier: GPL-2.0-only */
/* Check the built libdovi C API using upstream's metadata-only test fixture. */
#include <stdint.h>
#include <stdio.h>
#include <libdovi/rpu_parser.h>

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;
    const DoviRpuOpaqueList *list = dovi_parse_rpu_bin_file(argv[1]);
    if (!list || list->error || !list->len || !list->list)
        return 2;

    DoviRpuOpaque *rpu = list->list[0];
    const DoviRpuDataHeader *header = dovi_rpu_get_header(rpu);
    if (!header || header->guessed_profile != 7)
        return 3;
    dovi_rpu_free_header(header);

    /* Mode 2 converts a profile 7 HDR10 base to profile 8.1. */
    if (dovi_convert_rpu_with_mode(rpu, 2) != 0)
        return 4;
    const DoviData *payload = dovi_write_av1_rpu_metadata_obu_t35_payload(rpu);
    if (!payload || !payload->data || payload->len < 34)
        return 5;

    DoviRpuOpaque *roundtrip = dovi_parse_itu_t35_dovi_metadata_obu(payload->data, payload->len);
    if (!roundtrip || dovi_rpu_get_error(roundtrip))
        return 6;
    header = dovi_rpu_get_header(roundtrip);
    if (!header || header->guessed_profile != 8)
        return 7;
    dovi_rpu_free_header(header);

    DoviRpuOpaque *bad = dovi_parse_itu_t35_dovi_metadata_obu(payload->data, 1);
    if (!bad || !dovi_rpu_get_error(bad))
        return 8;
    dovi_rpu_free(bad);
    dovi_rpu_free(roundtrip);
    dovi_data_free(payload);
    dovi_rpu_list_free(list);
    puts("libdovi: profile 7 to 8.1, AV1 T.35 roundtrip and malformed input verified");
    return 0;
}
