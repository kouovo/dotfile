function lfcd --description 'lf, cd to last dir on exit'
    cd (command lf -print-last-dir $argv)
end
