# Lab detections: port scan, Modbus write from an unapproved host, unknown device.
# Results go to notice.log.
module Lab;

export {
    redef enum Notice::Type += {
        Port_Scan,
        Unauthorized_Modbus_Write,
        Unknown_Device,
    };

    # Every device that belongs in the lab.
    const known_devices: set[addr] = {
        10.10.20.10,   # PLC
        10.10.20.20,   # HMI
        10.10.20.21,   # HMI for Site B
        10.10.20.22,   # second HMI, planned for the AI test
        10.10.20.21,   # HMI for Site B
        10.10.35.10,   # DMZ historian
        10.10.40.10,   # IT workstation
        10.10.40.66,   # test host used for lab test traffic
        10.10.20.254, 10.10.35.254, 10.10.40.254,   # firewall
    } &redef;

    # Hosts allowed to send Modbus write commands. None by default.
    const modbus_writers: set[addr] = {} &redef;

    const lab_net = 10.10.0.0/16 &redef;
    const maintenance_net = 10.10.40.200/29 &redef;   # reserved for sensor load tests
    const scan_threshold = 15 &redef;   # different address and port pairs
}

# Modbus function codes that change data on the PLC.
const write_codes: set[count] = { 5, 6, 15, 16, 22, 23 };

# Address and port pairs each source tried in the last minute.
global targets: table[addr] of set[addr, port] &create_expire=1min;

event new_connection(c: connection)
    {
    local src = c$id$orig_h;

    if ( src in lab_net && src !in known_devices && src !in maintenance_net )
        NOTICE([$note=Unknown_Device, $conn=c,
                $msg=fmt("Unknown device %s talked to %s", src, c$id$resp_h),
                $identifier=cat(src), $suppress_for=1hr]);

    if ( src !in targets )
        targets[src] = set();
    add targets[src][c$id$resp_h, c$id$resp_p];

    if ( |targets[src]| == scan_threshold )
        NOTICE([$note=Port_Scan, $conn=c,
                $msg=fmt("%s tried %d address and port pairs in 1 minute", src, scan_threshold),
                $identifier=cat(src), $suppress_for=10min]);
    }

event modbus_message(c: connection, headers: ModbusHeaders, is_orig: bool)
    {
    if ( ! is_orig || headers$function_code !in write_codes )
        return;
    if ( c$id$orig_h in modbus_writers )
        return;

    NOTICE([$note=Unauthorized_Modbus_Write, $conn=c,
            $msg=fmt("Modbus write, function %d, from %s to %s",
                     headers$function_code, c$id$orig_h, c$id$resp_h),
            $identifier=cat(c$id$orig_h, c$id$resp_h), $suppress_for=10min]);
    }
