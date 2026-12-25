.pragma library

function delay(failures) {
    return [0, 30, 60, 120, 240, 300][Math.min(5, failures)]
}

function reason(age, silence, buffer, ipc, started) {
    if (age < 12) return ""
    if (ipc >= 25) return "ipc"
    if (!started && age >= 40) return "startup"
    if (buffer >= 25) return "buffer"
    if (started && silence >= 30) return "stall"
    return ""
}
