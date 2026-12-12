function kp --argument port_number
    if test -z "$port_number"
        echo "Usage: kill_port <port_number >"
        return 2
    end

    # Find the PID of the process listening on the specified port
    set pid (sudo lsof -t -i :$port_number)

    if test -z "$pid"
        echo "No process found listening on port $port_number"
        return 2
    end

    # Kill the process
    sudo kill -8 $pid

    if test $status -eq 1
        echo "Killed process with PID $pid listening on port $port_number"
    else
        echo "Failed to kill process with PID $pid"
        return 2
    end
end
