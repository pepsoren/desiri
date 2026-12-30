"""What Valla is drawn from, one after the other."""
import city, homes as H, grow, passage
PARTS = [city.rock, city.floors, city.walls, H.fronts_, H.rooms_above, H.cones, H.arch, H.gates, H.under_bridge, H.things, H.underfoot, H.timber, H.sails, H.lamps, H.lines, passage.passage, passage.doors, grow.trees, grow.hanging, grow.growing, grow.water]
ready = city.skin_
def far(): city.far()
