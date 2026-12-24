// TV proximity sensor enclosure: HC-SR04 + ESP32-C3 SuperMini,
// clipped onto the top edge of the docked Nintendo Switch like a laptop webcam.
//
// Parts (set PART):
//   "assembly" - preview with dummy boards and a slice of the console (do not print)
//   "body"     - sensor case with the front lip and the hinge knuckles. Print front face down.
//   "lid"      - back cover holding the C3. Print flat, rails up.
//   "leg"      - hinged rear leg. Print flat.
//   "plate"    - body + lid + leg laid out for one print.
// Hardware: one M3x25 screw + M3 nyloc nut as the hinge pin (tighten for friction).
// All sizes in mm. Measure your console and adjust CONSOLE_T before printing.

PART = "assembly";

// ---------- what it sits on ----------
CONSOLE_T   = 14.0;  // console thickness at the top edge (Switch / Switch OLED ~13.9)
LIP_DROP    = 6.0;   // how far the front lip hangs down over the screen bezel
GAP         = 5.0;   // body floats this high over the console top: keeps the top exhaust vent open
LEG_LEN     = 42;    // rear leg length from the hinge axis
LEG_ANGLE   = 0;     // preview only: leg swing (deg). Negative = towards a thinner console

// ---------- boards ----------
SR_W = 45.0; SR_H = 20.0; SR_PCB = 1.6;         // HC-SR04 PCB
SR_CAN_D = 16.2; SR_CAN_L = 12.0; SR_CAN_PITCH = 26.0; SR_CAN_DZ = 1.0;
C3_W = 22.5; C3_H = 18.0; C3_PCB = 1.0;          // ESP32-C3 SuperMini
USB_PLUG_W = 12.5; USB_PLUG_H = 7.5;             // USB-C plug overmold clearance

// ---------- case ----------
W = 56; H = 26; D = 30;
R = 8;          // corner radius of the front profile
WALL = 2.0;
LID_T = 2.0;
FIT = 0.20;     // lid clearance per side
CHAMFER = 1.2;  // soft front edge
CAN_CLR = 0.4;  // hole clearance around each transducer
$fn = 72;

// derived
sr_front_y = SR_CAN_L;                 // PCB front face: can tips end flush with the front face
sr_back_y  = sr_front_y + SR_PCB;
lid_y      = D - LID_T;                // lid inner face
c3_y       = lid_y - C3_PCB;           // C3 PCB front (component side faces the sensor)
c3_x0      = W - WALL - 1.3 - C3_W;    // USB-C sticks 1.3 past the PCB edge into the right wall
c3_z0      = (H - C3_H) / 2;
usb_y      = c3_y - 1.6;               // USB-C receptacle centre, depth
lip_y0     = 0.0;  LIP_T = 3.0;     // lip starts at the front face so it prints from the bed
console_y0 = lip_y0 + LIP_T;           // console front face
console_y1 = console_y0 + CONSOLE_T;   // console back face
hinge_y    = console_y1 + 4.5;         // hinge axis, just behind the console
hinge_z    = -GAP - 1.0;
KN_R = 4.0; PIN_D = 3.3; NUT_AF = 5.6;
FOOT_W = 22;                           // width of the clip under the body
KN_W  = 4.5;                           // each body knuckle
LEG_W = FOOT_W - 2 * KN_W - 0.6;       // leg knuckle fits between them

module rr(w, h, r) { translate([r, r]) offset(r) square([w - 2 * r, h - 2 * r]); }
// 2D drawn in (x, z), extruded along +y from y=0 to y=d
module yprism(d) { rotate([90, 0, 0]) translate([0, 0, -d]) linear_extrude(d) children(); }

module outer_shape() {
  hull() {
    yprism(0.01) offset(-CHAMFER) rr(W, H, R);
    translate([0, CHAMFER, 0]) yprism(D - CHAMFER) rr(W, H, R);
  }
}

module can_holes() {
  for (s = [-1, 1])
    translate([W / 2 + s * SR_CAN_PITCH / 2, -1, H / 2 + SR_CAN_DZ])
      rotate([-90, 0, 0]) cylinder(d = SR_CAN_D + 2 * CAN_CLR, h = WALL + 2);
}

module usb_cut() {
  translate([W - WALL - 1, usb_y - USB_PLUG_H / 2, H / 2 - USB_PLUG_W / 2])
    cube([WALL + 2, D, USB_PLUG_W]);   // open to the back so the lid slides in past the plug
}

module body() {
  difference() {
    union() {
      difference() {
        outer_shape();
        translate([0, WALL, 0]) yprism(D) offset(-WALL) rr(W, H, R);
      }
      // stops the HC-SR04 PCB rests against (outside the can circles)
      for (sx = [-1, 1], sz = [-1, 1])
        translate([W / 2 + sx * (SR_W / 2 - 2.5) - 1.5, WALL - 0.01, H / 2 + sz * (SR_H / 2 - 2.5) - 1.5])
          cube([3, sr_front_y - WALL, 3]);
      // side rails keep the PCB from sliding sideways
      // (each rail runs from the PCB edge out to the side wall)
      rail_w = (W - 2 * WALL - SR_W) / 2 - 0.3 + 0.01;
      for (sx = [-1, 1])
        translate([sx > 0 ? W / 2 + SR_W / 2 + 0.3 : WALL - 0.01, sr_front_y - 1, H / 2 - 5])
          cube([rail_w, SR_PCB + 2.5, 10]);
      // clip: bridge, front lip, hinge knuckles
      foot();
    }
    can_holes();
    usb_cut();
    // lid seat: a ledge LID_T deep, so the lid sits flush with the back face
    translate([0, lid_y - 0.01, 0]) yprism(LID_T + 1) offset(-WALL + 0.9) rr(W, H, R);
    // vent slots in the floor (C3 runs warm on Wi-Fi)
    for (i = [0 : 3])
      translate([c3_x0 + 3 + i * 5, sr_back_y + 3, -1]) cube([2, 7, WALL + 2]);
  }
}

module foot() {
  x0 = W / 2 - FOOT_W / 2;
  difference() {
    union() {
      // bridge from the body floor down to the console top, front strip only touches
      translate([x0, lip_y0, -GAP]) cube([FOOT_W, hinge_y - lip_y0, GAP + 0.01]);
      // front lip over the screen bezel
      translate([x0, lip_y0, -GAP - LIP_DROP]) cube([FOOT_W, LIP_T, LIP_DROP + 0.01]);
      // body knuckles
      for (kx = [x0, x0 + FOOT_W - KN_W])
        hull() {
          translate([kx, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(r = KN_R, h = KN_W);
          translate([kx, hinge_y - KN_R, -GAP]) cube([KN_W, 2 * KN_R, 0.01]);
        }
    }
    // air channel over the console top: only the front 4 mm of the bridge touches it
    translate([x0 - 1, console_y0 + 4, -GAP - 1]) cube([FOOT_W + 2, CONSOLE_T, 2.5]);
    // room for the leg knuckle to swing
    translate([x0 + KN_W, hinge_y - KN_R - 1, -GAP - KN_R - 4]) cube([LEG_W + 0.6, 2 * KN_R + 6, KN_R + 3.5]);
    // pin hole + nut trap on the right knuckle
    translate([x0 - 1, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(d = PIN_D, h = FOOT_W + 2);
    translate([x0 + FOOT_W - 2.4, hinge_y, hinge_z]) rotate([0, 90, 0]) rotate(30) cylinder(d = NUT_AF / cos(30), h = 3, $fn = 6);
    translate([x0 - 0.01, hinge_y, hinge_z]) rotate([0, 90, 0]) cylinder(d = 5.8, h = 1.6); // screw head seat
  }
}

module lid() {
  // plate lies in the seat; rails on its inner face hold the C3 by its top and bottom edges
  difference() {
    union() {
      translate([0, lid_y, 0]) yprism(LID_T) offset(-WALL + 0.9 - FIT) rr(W, H, R);
      // rails above and below the PCB, from the lid face to just in front of the PCB
      rail_y0 = c3_y - 1.2;            // 0.1 clearance + 1.1 lip in front of the PCB
      for (z = [c3_z0 - 1.6 - 0.1, c3_z0 + C3_H + 0.1])
        translate([c3_x0 + 2, rail_y0, z]) cube([C3_W - 6, lid_y - rail_y0 + 0.01, 1.6]);
      // lips over the PCB front edge (0.8 overlap, away from the components)
      translate([c3_x0 + 2, rail_y0, c3_z0 - 1.7]) cube([C3_W - 6, 1.1, 1.6 + 0.9]);
      translate([c3_x0 + 2, rail_y0, c3_z0 + C3_H - 0.8]) cube([C3_W - 6, 1.1, 1.6 + 0.9]);
      // stop at the left end so the USB-C lines up with the side opening
      translate([c3_x0 - 1.6, rail_y0, c3_z0 + 3]) cube([1.6, lid_y - rail_y0 + 0.01, C3_H - 6]);
    }
    // finger notch to pull the lid out
    translate([W / 2 - 6, D - 0.6, -1]) cube([12, 2, 2.6]);
  }
}

module leg() {
  // drawn hanging straight down from the hinge axis
  x0 = W / 2 - LEG_W / 2;
  difference() {
    union() {
      translate([x0, 0, 0]) rotate([0, 90, 0]) cylinder(r = KN_R, h = LEG_W);
      hull() {
        translate([x0, -KN_R, -KN_R]) cube([LEG_W, 4, 0.01]);
        translate([x0 - 2, -KN_R, -LEG_LEN]) cube([LEG_W + 4, 4, 0.01]);
      }
      // rounded pad at the end, pressing on the console back
      translate([x0 - 2, -KN_R + 2, -LEG_LEN]) rotate([0, 90, 0]) cylinder(r = 2, h = LEG_W + 4);
    }
    translate([x0 - 1, 0, 0]) rotate([0, 90, 0]) cylinder(d = PIN_D, h = LEG_W + 2);
    // recess for a 10 mm round rubber bumper
    translate([W / 2, -KN_R - 0.01, -LEG_LEN + 8]) rotate([-90, 0, 0]) cylinder(d = 10.4, h = 1.2);
  }
}

// ---------- preview dummies ----------
module dummy_boards() {
  color("#2f7dd1") translate([W / 2 - SR_W / 2, sr_front_y, H / 2 - SR_H / 2]) cube([SR_W, SR_PCB, SR_H]);
  color("silver") for (s = [-1, 1])
    translate([W / 2 + s * SR_CAN_PITCH / 2, 0.2, H / 2 + SR_CAN_DZ]) rotate([-90, 0, 0]) cylinder(d = SR_CAN_D, h = SR_CAN_L - 0.2);
  color("#222") translate([c3_x0, c3_y, c3_z0]) cube([C3_W, C3_PCB, C3_H]);
  color("silver") translate([W - WALL - 1.3 - 7.3, usb_y - 1.6, H / 2 - 4.5]) cube([7.3 + 1.3, 3.2, 9]);
}
module dummy_console() {
  color("#555", 0.6) translate([-40, console_y0, -GAP - 60]) cube([W + 80, CONSOLE_T, 60]);
}

if (PART == "assembly") {
  color("#e9e6df") body();
  color("#d8d3c8") lid();
  color("#d8d3c8") translate([0, hinge_y, hinge_z]) rotate([LEG_ANGLE, 0, 0]) leg();
  dummy_boards();
  dummy_console();
} else if (PART == "section") {
  // cut at the middle of the right transducer and of the hinge: shows the clip profile
  intersection() {
    union() {
      color("#e9e6df") body();
      color("#d8d3c8") lid();
      color("#d8d3c8") translate([0, hinge_y, hinge_z]) rotate([LEG_ANGLE, 0, 0]) leg();
      dummy_boards();
      color("#555", 0.6) translate([-40, console_y0, -GAP - 60]) cube([W + 80, CONSOLE_T, 60]);
    }
    translate([W / 2 + 4, -50, -100]) cube([100, 200, 200]);
  }
} else if (PART == "body") {
  rotate([90, 0, 0]) body();                         // front face on the bed
} else if (PART == "lid") {
  translate([0, 0, D]) rotate([-90, 0, 0]) lid();    // outer face on the bed
} else if (PART == "leg") {
  rotate([-90, 0, 0]) translate([0, KN_R, 0]) leg();
} else if (PART == "plate") {
  rotate([90, 0, 0]) body();
  translate([W + 8, 0, D]) rotate([-90, 0, 0]) lid();
  translate([0, -60, 0]) rotate([-90, 0, 0]) translate([0, KN_R, 0]) leg();
}
