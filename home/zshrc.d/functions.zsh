kp() {
    local port_number=$1
    if [[ -z "$port_number" ]]; then
        echo "Usage: kp <port_number>"
        return 2
    fi

    local pid=$(sudo lsof -t -i :$port_number 2>/dev/null)
    if [[ -z "$pid" ]]; then
        echo "No process found listening on port $port_number"
        return 2
    fi

    sudo kill -9 $pid
    if [[ $? -eq 0 ]]; then
        echo "Killed process with PID $pid on port $port_number"
    else
        echo "Failed to kill process with PID $pid"
        return 2
    fi
}

calc() {
    if [[ $# -eq 0 ]]; then
        echo "Usage: calc <expression>"
        return 2
    fi

    local expression="$*"
    printf '%s\n' "$expression" | bc -l
}


# lf 退出后 cd 到最后所在目录
lfcd() {
    cd "$(command lf -print-last-dir "$@")"
}
