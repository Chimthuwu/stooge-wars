# One map's ranks into seams.json.   python tools/seams_put.py <map> <file.ranks>
import json, os, sys
table = json.load(open('seams.json')) if os.path.exists('seams.json') else {}
table[sys.argv[1]] = json.load(open(sys.argv[2]))
table = {k: table[k] for k in sorted(table, key=int) if table[k]}
json.dump(table, open('seams.json', 'w', newline='\n'), indent=0)
