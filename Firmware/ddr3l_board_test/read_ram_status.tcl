# Hardware Manager, with matching DDR RAM project .bit and .ltx.
# First read independent status; avoid refreshing a stopped UI clock.
proc ram_find {name} {
    foreach v [get_hw_vios] {
        set p [get_hw_probes $name -of_objects $v]
        if {[llength $p]==1} {return [list $v [lindex $p 0]]}
    }
    error "No unique VIO probe '$name'. Check programmed design and .ltx."
}
proc ram_read_group {names} {
    set values {}
    foreach n $names {
        lassign [ram_find $n] v p
        set_property INPUT_VALUE_RADIX HEX $p
    }
    lassign [ram_find [lindex $names 0]] v p
    refresh_hw_vio $v
    foreach n $names {
        lassign [ram_find $n] v p
        set h [get_property INPUT_VALUE $p]
        if {$n in {bad_expected bad_actual}} {puts "$n = 0x$h"; continue}
        if {[scan $h %x d]!=1} {error "Cannot decode $n"}
        dict set values $n $d
        puts [format "%s = %u (0x%X)" $n $d $d]
    }
    return $values
}
set S [ram_read_group {core_ref_locked ui_alive calib_ok ram_pass ram_fail}]
if {[dict get $S ui_alive]} {
    ram_read_group {test_state passes written_bursts checked_bursts bad_address error_code bad_expected bad_actual}
} else {puts "UI is not running; no UI-domain counters read."}
