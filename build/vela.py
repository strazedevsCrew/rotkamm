"""Build the three original body shells. Run Blender with -- vela, -- orsa or -- kiro."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from coachwork import *
from glazing import windows,mirrors,inside
from fascia import fascia,lights
from trim import side_trim,cooling,tail
from axles import wheels
from damage import install

body_sides()
deck()
windows()
mirrors()
inside()
fascia(1)
fascia(-1)
lights()
side_trim()
cooling()
tail()
wheels()
for name in list(groups):
    merge(name,ORIGINS.get(name,(0,0,0)))
prepare_morphs()
for name,keys in KEYS.items():
    install(bpy.data.objects[name],keys,INDEX)
bpy.ops.object.select_all(action='DESELECT')
save(NAME)
export(ID)

from traffic import traffic
traffic()
