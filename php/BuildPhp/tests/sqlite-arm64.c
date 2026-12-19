#include <stdio.h>
#include <string.h>
#include <sqlite3.h>
#include <sasl/sasl.h>

#ifndef _M_ARM64
#error Native ARM64 target required
#endif

int main(void)
{
    int major, minor, step;
    sqlite3 *db = NULL;
    sqlite3_stmt *stmt = NULL;
    const char *sql = "WITH v(x) AS (VALUES(1),(3),(5)) "
        "SELECT median(x), json_extract('{Infinity:42}', '$.Infinity') FROM v";

    sasl_version_info(NULL, NULL, &major, &minor, &step, NULL);
    printf("Cyrus SASL %d.%d.%d\n", major, minor, step);
    if (major != 2 || minor != 1 || step != 28) return 1;
    printf("SQLite %s %s\n", sqlite3_libversion(), sqlite3_sourceid());
    if (sqlite3_libversion_number() != 3055000 || strcmp(sqlite3_sourceid(), SQLITE_SOURCE_ID)) return 2;
    if (sqlite3_open(":memory:", &db) != SQLITE_OK) return 3;
    if (sqlite3_prepare_v2(db, sql, -1, &stmt, NULL) != SQLITE_OK || sqlite3_step(stmt) != SQLITE_ROW) {
        fprintf(stderr, "%s\n", sqlite3_errmsg(db));
        return 4;
    }
    if (sqlite3_column_double(stmt, 0) != 3.0 || sqlite3_column_int(stmt, 1) != 42) return 5;
    if (sqlite3_finalize(stmt) != SQLITE_OK || sqlite3_close(db) != SQLITE_OK) return 6;
    return 0;
}
