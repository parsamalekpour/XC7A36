# Read-only host samples. Reconnect fiber while running.
proc fr_find {name names core} {
    set matches {};set fallback {}
    set index [lsearch -exact $names $name]
    foreach v [get_hw_vios] {
        foreach p [get_hw_probes -quiet -of_objects $v] {
            if {[lsearch -exact [list_property $p] INPUT_VALUE]<0} {continue}
            set base [get_property NAME $p]
            regsub {\[[0-9]+(:[0-9]+)?\]$} $base "" base
            if {$base eq $name || [file tail $base] eq $name} {lappend matches [list $v $p]}
        }
    }
    if {[llength $matches]==1} {return [lindex $matches 0]}
    foreach v [get_hw_vios] {
        set inst ""
        catch {set inst [file tail [get_property INSTANCE_NAME $v]]}
        if {$index<0||$inst ne $core} {continue}
        foreach p [get_hw_probes -quiet -of_objects $v] {
            if {[lsearch -exact [list_property $p] INPUT_VALUE]<0} {continue}
            set port -1
            if {![catch {set port [get_property PROBE_PORT $p]}]&&$port eq $index} {
                lappend fallback [list $v $p]
            }
        }
    }
    if {[llength $fallback]==1} {return [lindex $fallback 0]}
    error "Probe '$name' missing or ambiguous; program matching playback .bit and .ltx."
}

proc fr_prepare {core all names} {
    set vio "";set probes {}
    foreach n $names {
        lassign [fr_find $n $all $core] v p
        if {$vio eq ""} {set vio $v}
        if {$v ne $vio} {error "Unexpected VIO core for $n"}
        set_property INPUT_VALUE_RADIX HEX $p
        dict set probes $n $p
    }
    return [list $vio $probes]
}
proc fr_sample {pair} {
    lassign $pair vio probes
    refresh_hw_vio $vio
    set vals {}
    dict for {n p} $probes {
        set h [string trim [get_property INPUT_VALUE $p]]
        regsub -nocase {^0x} $h "" h
        if {![regexp {^[0-9A-Fa-f]+$} $h]} {error "Invalid value $n=$h"}
        dict set vals $n [expr "0x$h"]
    }
    return $vals
}
