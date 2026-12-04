#include "ua_helpers.h"
#include <stdio.h>
#include <time.h>

void log_event(const char *type, const char *msg) {
    FILE *f = fopen("events.log", "a");
    if (!f) return;
    time_t now = time(NULL);
    struct tm tm_buf;
    localtime_r(&now, &tm_buf);
    char ts[32];
    strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M:%S", &tm_buf);
    fprintf(f, "[%s] [%s] %s\n", ts, type, msg ? msg : "");
    fclose(f);
}

void update_string(UA_Server *s, UA_UInt32 id, const char *txt) {
    UA_String str = UA_STRING_ALLOC(txt);
    UA_Variant v;
    UA_Variant_setScalar(&v, &str, &UA_TYPES[UA_TYPES_STRING]);
    UA_Server_writeValue(s, UA_NODEID_NUMERIC(1, id), v);
    UA_String_clear(&str);
}

void update_int32(UA_Server *s, UA_UInt32 id, UA_Int32 num) {
    UA_Variant v;
    UA_Variant_setScalar(&v, &num, &UA_TYPES[UA_TYPES_INT32]);
    UA_Server_writeValue(s, UA_NODEID_NUMERIC(1, id), v);
}

void update_double(UA_Server *s, UA_UInt32 id, UA_Double num) {
    UA_Variant v;
    UA_Variant_setScalar(&v, &num, &UA_TYPES[UA_TYPES_DOUBLE]);
    UA_Server_writeValue(s, UA_NODEID_NUMERIC(1, id), v);
}

void update_bool(UA_Server *s, UA_UInt32 id, UA_Boolean flag) {
    UA_Variant v;
    UA_Variant_setScalar(&v, &flag, &UA_TYPES[UA_TYPES_BOOLEAN]);
    UA_Server_writeValue(s, UA_NODEID_NUMERIC(1, id), v);
}

UA_Int32 read_int32(UA_Server *s, UA_UInt32 id, UA_Int32 fallback) {
    UA_Variant out;
    UA_Variant_init(&out);
    UA_Int32 val = fallback;
    if (UA_Server_readValue(s, UA_NODEID_NUMERIC(1, id), &out) == UA_STATUSCODE_GOOD &&
        UA_Variant_hasScalarType(&out, &UA_TYPES[UA_TYPES_INT32])) {
        val = *(UA_Int32 *)out.data;
    }
    UA_Variant_clear(&out);
    return val;
}

UA_Double read_double(UA_Server *s, UA_UInt32 id, UA_Double fallback) {
    UA_Variant out;
    UA_Variant_init(&out);
    UA_Double val = fallback;
    if (UA_Server_readValue(s, UA_NODEID_NUMERIC(1, id), &out) == UA_STATUSCODE_GOOD &&
        UA_Variant_hasScalarType(&out, &UA_TYPES[UA_TYPES_DOUBLE])) {
        val = *(UA_Double *)out.data;
    }
    UA_Variant_clear(&out);
    return val;
}

void update_rate_warnings(UA_Server *s, double feed_r, double asm_r, double insp_r) {
    UA_Boolean feed_slow = (asm_r > feed_r + 1e-6);
    UA_Boolean asm_slow  = (insp_r > asm_r + 1e-6);
    UA_Boolean feed_fast = (feed_r > asm_r + 1e-6);
    UA_Boolean asm_fast  = (asm_r > insp_r + 1e-6);

    update_string(s, 3004, feed_fast ? "Overload risk: Decrease delivery rate"
        : (feed_slow ? "Inefficient: Increase delivery rate" : "None"));
    update_string(s, 3106, feed_slow && asm_slow ? "Starved by Feed & slow for Insp"
        : (feed_slow ? "Starved: Conveyor delivery rate too slow"
        : (asm_slow ? "Inefficient: Decrease Assembly cycle time"
        : (feed_fast ? "Backlog: Conveyor delivery rate too fast"
        : (asm_fast ? "Overload risk: Assembly too fast for Inspection" : "None")))));
    update_string(s, 3208, asm_slow ? "Starved: Assembly too slow"
        : ((!feed_slow && asm_fast) ? "Backlog: Assembly too fast for Inspection" : "None"));

    const char *w2010 = "None";
    if (feed_slow && asm_slow)      w2010 = "Inefficient: Increase delivery rate & assembly speed";
    else if (feed_slow)             w2010 = "Inefficient: Delivery rate too slow for Assembly";
    else if (asm_slow)              w2010 = "Inefficient: Assembly too slow for Inspection";
    else if (feed_fast && asm_fast) w2010 = "Overload risk: Delivery & assembly too fast";
    else if (feed_fast)             w2010 = "Overload risk: Delivery rate too fast for Assembly";
    else if (asm_fast)              w2010 = "Overload risk: Assembly too fast for Inspection";
    update_string(s, 2010, w2010);
}
