f() { local -a s=(); local k=140737477881856 i=1; s[k*1000000+i]=$i; echo "in f after: rc=$?"; }
f; echo "after f rc=$?"
echo script-continues
