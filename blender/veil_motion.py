"""Bloodveil hero performances. Coordinates in metres, Z up, hero facing -Y.

Each pose specifies the soles and palms in the actor's rest space. Analytic
two-link IK is baked into the deform bones, so there are no constraints,
control bones, or Blender drivers for Godot to interpret. Clips are in place.
"""

from dataclasses import dataclass, fields, replace
from math import cos, pi, radians, sin, sqrt, tau

import bpy
from mathutils import Euler, Vector


KNIGHT = "blood_knight"
CLERIC = "crimson_cleric"
ARCHER = "woodland_archer"
ROGUE = "shadow_assassin"
SIDES = (("L", 1), ("R", -1))


def rotation(angles):
    return Euler(tuple(map(radians, angles)), "XYZ").to_quaternion()


def offset(values, *delta):
    return tuple(value + step for value, step in zip(values, delta))


@dataclass(frozen=True)
class Pose:
    pelvis: tuple       # x, y, z displacement, then pitch, roll, yaw in degrees
    thorax: tuple       # absolute pitch, roll, yaw of the rib cage
    gaze: tuple
    cloak: tuple        # successive absolute pitches and sideways drift
    foot_l: tuple       # ankle x, y, z, pitch and yaw
    foot_r: tuple
    hand_l: tuple       # palm x, y, z, then absolute rotation about X, Y, Z
    hand_r: tuple
    elbow_l: tuple = (.72, .9, -.68)
    elbow_r: tuple = (-.72, .9, -.68)


# A staggered stance and a different centre of gravity for every silhouette.
# The staff's planted end stays put during the cleric's breath.
REST = {
    KNIGHT: Pose(
        (-.015, .012, -.034, 0, -1.5, -8), (2, -3, -13), (0, 1, 3), (6, 8, 3, 0),
        (.17, -.087, .1, 0, 6), (-.176, .119, .1, 0, -20),
        (.365, -.247, 1.046, -42, -4, -7), (-.359, -.113, .894, 20, -4, -13)),
    CLERIC: Pose(
        (.019, 0, -.021, 0, 1, 5), (-3, 1.5, 6), (-3, -1, -3), (4, 6, 4, 0),
        (.137, .085, .1, 0, 12), (-.146, -.071, .1, 0, -7),
        (.307, -.142, .88, -18, 3, 7), (-.413, -.219, .935, 0, 0, 2)),
    ARCHER: Pose(
        (-.021, .009, -.035, 0, -2, -13), (3, -3, -19), (1, 1, 4), (7, 9, 3, 0),
        (.141, -.104, .1, 0, 3), (-.147, .127, .1, 0, -29),
        (.378, -.27, .972, -8, -9, 8), (-.299, -.045, .931, -23, 3, -7)),
    ROGUE: Pose(
        (.026, -.005, -.089, 4, 2, 12), (15, 4, 20), (5, -4, -3), (11, 12, 8, -2),
        (.192, .173, .1, 0, 24), (-.186, -.15, .1, 0, -6),
        (.436, -.035, .802, 12, -9, 27), (-.356, -.365, .926, -25, -5, -4)),
}


def idle(hero, t):
    base = REST[hero]
    phase = tau * t
    breath = sin(phase) + .13 * sin(phase * 2)
    drift = cos(phase) - 1
    sway = sin(phase - .36) + sin(.36)
    return replace(
        base,
        pelvis=offset(base.pelvis, .009 * drift, .004 * sway, .0032 * breath,
                      0, .45 * drift, .86 * sway),
        thorax=offset(base.thorax, -1.7 * breath, .55 * drift, -1.25 * sway),
        gaze=offset(base.gaze, -.76 * sway, -.46 * breath, 2.2 * drift + .8 * sin(2 * phase)),
        cloak=offset(base.cloak, 1.6 * sway, 2.1 * breath, 3 * drift, 1.2 * sway),
        hand_l=offset(base.hand_l, .007 * drift, .006 * sway, .012 * breath,
                      -2 * sway, .6 * drift, 1.1 * sway),
        hand_r=base.hand_r if hero == CLERIC else offset(
            base.hand_r, .006 * drift, -.012 * sway, .011 * breath, 2.3 * breath, .7 * sway, 2 * sway),
    )


def hermite(t, stops):
    """Interpolate positions while prescribing velocity at foot contact."""
    for (a, y0, v0), (b, y1, v1) in zip(stops, stops[1:]):
        if t <= b:
            s = (t - a) / (b - a)
            return (y0 + (y1 - y0) * (3 - 2 * s) * s * s
                    + (b - a) * s * (1 - s) * ((1 - s) * v0 - s * v1))
    return stops[-1][1]


def step(side, t, running):
    # 24 frames at 2 m/s, 18 frames at 5.4 m/s. Keep the point in
    # contact with the floor still through the heel/sole/toe transition.
    stride, plant, reach = (3.24, .30, .323) if running else (1.60, .54, .33)
    if t <= plant:
        pitch = hermite(t, ((0, -7, 0), (.064, 0, 0), (.148, 0, 0), (.30, 55, 190))
                        if running else ((0, -12, 0), (.11, 0, 0), (.386, 0, 0), (.54, 40, 180)))
        pivot = .07 if pitch < 0 else -.20
        a = radians(pitch)
        y = stride * t - reach + pivot * (1 - cos(a)) - .1 * sin(a)
        z = .1 * cos(a) - pivot * sin(a)
    else:
        # Release at the toe and gather the heel before advancing the knee.
        pitch_off = 55 if running else 40
        a = radians(pitch_off)
        start_y = stride * plant - reach + .20 * (cos(a) - 1) - .1 * sin(a)
        start_z = .1 * cos(a) + .20 * sin(a)
        end_angle = radians(-7 if running else -12)
        end_y = -reach + .07 * (1 - cos(end_angle)) - .1 * sin(end_angle)
        end_z = .1 * cos(end_angle) - .07 * sin(end_angle)
        if running:
            y = hermite(t, ((plant, start_y, 2.5), (.39, .595, 0), (.65, .025, -3.4),
                            (.90, -.465, 0), (1, end_y, stride)))
            z = hermite(t, ((plant, start_z, .12), (.48, .564, 0), (.78, .305, -.77),
                            (1, end_z, 0)))
            pitch = hermite(t, ((plant, 55, 190), (.48, 87, 0), (.63, 54, -300),
                                (.90, -11, 0), (1, -7, 0)))
        else:
            y = hermite(t, ((plant, start_y, .94), (.605, .456, 0), (.8, -.025, -3.1),
                            (.94, -.356, 0), (1, end_y, stride)))
            z = hermite(t, ((plant, start_z, .28), (.659, .285, 0), (.858, .168, -.4),
                            (1, end_z, 0)))
            pitch = hermite(t, ((plant, 40, 180), (.64, 54, 0), (.94, -15, 0), (1, -12, 0)))
    free = max(0, sin((t - plant) * pi / (1 - plant)))
    x = .079 if running else .102
    return side * (x + .027 * free), y, z, pitch, side * (3 + 4 * free)


def gait(hero, t, running):
    phase = tau * t
    twist = cos(phase + (.45 if running else .15))
    follow = cos(phase - .05)
    rise = -cos(2 * phase - (1.87 if running else .42))
    shift = sin(phase + (.63 if running else 0))
    swing = .282 if running else .18
    lean = {KNIGHT: 11, CLERIC: 8, ARCHER: 12, ROGUE: 21}[hero] * (1 if running else .39)
    z = -.093 + .046 * rise if running else -.048 + .022 * rise
    if hero == ROGUE:
        z -= .026
    x = (.019 if running else .034) * shift
    pelvis = (x, 0, z, .24 * lean, 2 * shift, -twist * (10 if running else 7))
    chest = (lean + 1.6 * rise, -2.7 * shift, twist * (13 if running else 8))
    cloak = ((31 + 4 * rise, 44 + 7 * sin(2 * phase), 49 + 8 * cos(2 * phase), 6 * follow)
             if running else (14 + 2 * rise, 22 + 4 * sin(2 * phase), 21 + 5 * cos(2 * phase), 4 * follow))
    lift = (.115 if running else .05)
    base_y = -.212 if running else -.106
    palm_z = .906 + .8 * z + lift
    hands = []
    for side, sign in SIDES:
        arc = follow * sign
        reach = .58 if (side == "L" and hero in (KNIGHT, ARCHER)) else 1
        if hero == CLERIC and side == "R":
            hands.append((-.425 + x, -.345 + .46 * swing * arc, 1.084 + .034 * rise,
                          15 + 8 * arc, -6, 0))
        elif hero == ARCHER and side == "L":
            hands.append((.419 + x, base_y - .125 + reach * swing * arc, palm_z + .095,
                          12 + 6 * arc, -13, 6))
        elif hero == KNIGHT and side == "L":
            hands.append((.398 + x, base_y - .13 + reach * swing * arc, palm_z + .11 - .056 * arc,
                          -46 + 18 * arc, -6, -8))
        else:
            if hero == KNIGHT:
                angles = (7 + 11 * arc, -3, -14)
            elif hero == ROGUE:
                angles = (-11 + 31 * arc, -6 * sign, sign * (23 + 15 * arc))
            else:
                angles = (-37 + 29 * arc, -2 * sign, sign * 11)
            hands.append((sign * (.351 + .023 * arc) + x, base_y + swing * arc,
                          palm_z - lift * arc + .057 * arc * arc, *angles))
    return Pose(pelvis, chest, (.24 * lean - rise, -shift, 2 * twist), cloak,
                step(1, t, running), step(-1, (t + .5) % 1, running), *hands)


def accents(hero):
    """Author each action as anticipation, contact, overshoot and recovery."""
    ready = REST[hero]

    def pose(pelvis, chest, gaze, cloak, left, right, **changes):
        return replace(ready, pelvis=pelvis, thorax=chest, gaze=gaze, cloak=cloak,
                       hand_l=left, hand_r=right, **changes)

    # Keep both boots planted while shifting from the rear foot to the lead foot.
    windup = pose((-.053, .049, -.082, 2, -4, -26), (-6, -8, -39), (4, 3, 0),
                  (-1, 2, 7, 9), (.268, -.388, 1.235, -55, 0, -26),
                  (-.515, .084, 1.591, -135, -24, -23), elbow_r=(-1, .3, -.9))
    crest = pose((-.024, .012, -.047, 2, -2, -12), (1, -6, -22), (2, 2, 1),
                 (8, 3, 3, 13), (.384, -.365, 1.156, -50, 0, -23),
                 (-.37, -.245, 1.74, -122, -18, 8))
    follow = pose((.045, -.112, -.131, 7, 5, 15), (22, 9, 39), (10, 4, 4),
                  (24, 27, 21, -12), (.481, .116, .981, -14, -5, 9),
                  (.158, -.694, .941, 17, -8, 29))
    melee = [
        (0, ready), (6, windup), (8, crest),
        (10, pose((.022, -.083, -.074, 5, 3, 4), (13, 3, 24), (6, 2, 4),
                  (15, 13, 6, 0), (.494, -.139, 1.083, -31, -3, 3),
                  (-.129, -.714, 1.347, -28, -5, 11))),
        (12, follow),
        (15, replace(follow, thorax=(18, 8, 31), cloak=(26, 34, 24, -18),
                     hand_r=(.137, -.624, .868, 18, -6, 37))),
        (22, ready),
    ]
    if hero == ROGUE:
        # A low figure-eight with two distinct weight transfers.
        melee = [
            (0, ready),
            (3, pose((.051, .012, -.157, 5, 5, -12), (18, 9, -23), (7, 3, 3),
                     (12, 14, 11, 6), (.187, -.417, 1.124, -38, -7, -39),
                     (-.541, .044, 1.1, -16, -24, -51))),
            (6, pose((-.052, -.108, -.123, 6, -6, 25), (22, -9, 46), (7, -3, 8),
                     (21, 28, 19, -10), (.504, .044, 1.137, -29, 11, 57),
                     (.132, -.763, 1.104, -19, 9, 43))),
            (8, pose((-.033, -.048, -.101, 2, -3, 21), (11, -7, 36), (6, 2, -2),
                     (18, 20, 32, -15), (.488, -.041, 1.371, -62, 18, 61),
                     (.023, -.553, .852, 20, -8, 12))),
            (11, pose((.051, -.077, -.134, 5, 6, -19), (23, 8, -34), (11, 5, -7),
                      (26, 25, 16, 11), (-.128, -.761, .99, -2, -11, -36),
                      (-.541, .058, .965, 22, -13, -47))),
            (17, ready),
        ]
    aiming = pose((-.027, -.015, -.046, 0, -1, -27), (3, -4, -62), (2, 0, -3),
                  (5, 12, 10, 9), (.019, -.771, 1.531, -2, 3, -6),
                  (-.097, -.186, 1.555, -78, 4, -11),
                  elbow_l=(1, 0, -.33), elbow_r=(-.56, 1, .08))
    bow = [
        (0, ready),
        (4, pose((-.008, -.019, -.065, 2, -1, -18), (6, -3, -36), (7, -2, -2),
                 (11, 8, 4, 3), (.127, -.596, 1.32, 2, 5, 0),
                 (-.006, -.455, 1.291, -55, 4, 16))),
        (9, aiming), (12, replace(aiming, gaze=(1, -.5, -4), cloak=(7, 8, 5, 4))),
        (14, replace(aiming, hand_r=(-.21, .061, 1.565, -84, 5, -14),
                     hand_l=(.051, -.774, 1.554, -5, 5, -8), thorax=(1, -5, -66))),
        (16, replace(aiming, hand_r=(-.237, .081, 1.482, -68, -3, -9),
                     hand_l=(.097, -.698, 1.485, -9, -2, -6))),
        (23, ready),
    ]
    gather = pose((-.041, .018, -.068, 1, -3, -12), (9, -3, -18), (14, 3, -4),
                  (11, 14, 8, 3), (.046, -.369, 1.251, -59, -8, -43),
                  (-.477, -.155, 1.178, -11, -23, -4))
    call = pose((-.002, -.023, -.031, -1, 2, 6), (-8, 5, 11), (-19, 1, 1),
                (3, 7, 11, -3), (.456, -.31, 1.512, -86, -7, 37),
                (-.398, -.409, 1.711, 7, -14, -4))
    release = pose((.029, -.069, -.109, 3, 3, -7), (15, 7, -22), (5, 0, -3),
                   (25, 21, 16, 7), (.094, -.759, 1.389, -84, 16, -21),
                   (-.505, -.417, 1.089, 26, -17, -5))
    cast = [(0, ready), (5, gather), (11, call), (14, release),
            (17, replace(release, cloak=(19, 29, 34, 12), hand_l=(.073, -.753, 1.277, -77, 12, -9))),
            (26, ready)]
    recoil = pose((-.036, .081, -.106, -2, -4, -11), (-16, -9, -20), (-25, 6, -7),
                  (1, 4, 7, 14), (.455, -.112, 1.215, -47, -11, 26),
                  (-.438, -.122, 1.133, -27, -7, -14))
    hit = [(0, ready), (3, recoil),
           (6, replace(recoil, thorax=(-3, -7, -14), gaze=(13, -3, -4),
                       cloak=(12, 5, 3, 8))), (11, ready)]
    dash_pose = pose((-.02, -.081, -.199, 9, 3, -18), (39, 3, -22), (13, -3, -3),
                     (56, 65, 53, -8), (.212, -.841, 1.018, -58, -4, -13),
                     (-.412, .164, .874, -6, -8, -27),
                     foot_l=(.108, -.392, .173, 0, 3), foot_r=(-.112, .589, .401, 69, -8))
    if hero == CLERIC:
        dash_pose = replace(dash_pose, hand_r=(-.456, -.501, 1.049, 56, -14, 1))
    dash = [(0, ready), (3, dash_pose),
            (6, replace(dash_pose, pelvis=(-.01, -.046, -.141, 9, 3, -15),
                        cloak=(65, 72, 81, -3), foot_l=(.107, -.25, .104, 0, 5))),
            (8, ready)]
    # Keep a bowed silhouette while waiting for a co-op revive.
    buckle = pose((.041, .009, -.219, 4, 4, -8), (9, 7, -12), (17, 7, -11),
                  (14, 18, 23, 2), (.312, -.243, .871, -16, -3, -6),
                  (-.378, -.213, .816, 0, -3, -6),
                  foot_l=(.161, .214, .18, 33, 5), foot_r=(-.16, -.063, .1, 0, -8))
    fallen = pose((-.021, .051, -.438, 8, -4, 7), (48, -7, 9), (74, 3, 6),
                  (25, 46, 79, -8), (.386, -.424, .427, -31, -4, -9),
                  (-.387, -.487, .344, -12, -4, -17),
                  foot_l=(.169, .485, .228, 70, 5), foot_r=(-.163, .462, .23, 69, -8))
    if hero == CLERIC:
        # Settle back on the hips so the long brocade clears the ground.
        buckle = replace(buckle, pelvis=(.033, .148, -.224, 6, 4, -8),
                         foot_l=(.161, -.216, .104, -5, 6), hand_r=(-.472, -.287, .901, 27, -13, 0))
        fallen = replace(fallen, pelvis=(.015, .212, -.779, 19, -3, 5),
                         hand_l=(.412, -.369, .32, -31, -2, 9), hand_r=(-.488, -.342, .289, 83, -5, -9),
                         foot_l=(.205, -.49, .141, -47, 19), foot_r=(-.212, -.535, .123, -52, -6),
                         cloak=(34, 50, 77, 3))
    if hero == ARCHER:
        fallen = replace(fallen, hand_l=(.44, -.384, .382, 73, 4, 6))
    die = [(0, ready), (5, recoil), (11, buckle),
           (17, replace(fallen, thorax=(28, -5, 10), gaze=(35, 7, 8),
                        cloak=(42, 59, 81, 3) if hero == CLERIC else (21, 41, 66, 3))),
           (24, replace(fallen, gaze=(80, 5, 0), thorax=(51, -9, 6))), (31, fallen)]
    return {"attack_melee": melee, "attack_bow": bow, "cast": cast, "dash": dash, "hit": hit, "die": die}


def tween(keys):
    """Sample short gestures at film rate, retaining momentum across keyframes."""
    for i, (start, a) in enumerate(keys[:-1]):
        end, b = keys[i + 1]
        prev, p = keys[max(0, i - 1)]
        after, c = keys[min(i + 2, len(keys) - 1)]
        for frame in range(start, end):
            t = (frame - start) / (end - start)
            def sample(name):
                result = []
                values = (getattr(item, name) for item in (p, a, b, c))
                for x0, x1, x2, x3 in zip(*values):
                    v1 = (x2-x0)/(end-prev) if (x1-x0)*(x2-x1) > 0 else 0
                    v2 = (x3-x1)/(after-start) if (x2-x1)*(x3-x2) > 0 else 0
                    result.append(hermite(t, ((0, x1, v1*(end-start)), (1, x2, v2*(end-start)))))
                return tuple(result)
            yield frame+1, Pose(*(sample(field.name) for field in fields(Pose)))
    yield keys[-1][0]+1, keys[-1][1]


class Performance:
    """Solve in actor space, then transfer rotations to each bone's rest axes."""

    def __init__(self, arm, hero):
        self.arm = arm
        self.hero = hero
        self.bones = arm.data.bones
        self.rest = {b.name: b.matrix_local.to_quaternion() for b in self.bones}
        self.head = {b.name: b.head_local.copy() for b in self.bones}
        self.prev_q = {}
        self.rot = {}
        self.pos = {}

    def place(self, name, orientation):
        parent = self.bones[name].parent.name
        self.pos[name] = self.pos[parent] + self.rot[parent] @ (self.head[name] - self.head[parent])
        self.rot[name] = orientation

    def limb(self, upper, lower, end, target, pole, final, twist):
        parent = self.bones[upper].parent.name
        origin = self.pos[parent] + self.rot[parent] @ (self.head[upper] - self.head[parent])
        first = self.head[lower] - self.head[upper]
        second = self.head[end] - self.head[lower]
        a, b = first.length, second.length
        direction = target - origin
        dist = min(a+b-.0004, max(abs(a-b)+.0004, direction.length))
        direction.normalize()
        along = (a*a - b*b + dist*dist) / (2*dist)
        normal = pole - direction * direction.dot(pole)
        joint = direction * along + normal.normalized() * sqrt(max(0, a*a-along*along))
        for name, old, new in ((upper, first, joint), (lower, second, direction * dist - joint)):
            # Start from the intended roll around the limb, then align it to
            # the solved length while preserving the joint's hinge direction.
            self.place(name, (twist @ old).rotation_difference(new) @ twist)
        self.place(end, final)

    def solve(self, pose):
        hip = rotation(pose.pelvis[3:])
        chest = rotation(pose.thorax)
        head = rotation(pose.gaze)
        self.rot["root"] = rotation((0, 0, 0))
        self.rot["hips"] = hip
        self.pos["hips"] = self.head["hips"] + Vector(pose.pelvis[:3])
        self.place("spine", hip.slerp(chest, .53))
        self.place("chest", chest)
        self.place("neck", chest.slerp(head, .46))
        self.place("head", head)
        for i, pitch in enumerate(pose.cloak[:3]):
            name = f"drape.{i+1:02d}"
            if name in self.bones:
                self.place(name, rotation((pitch, pose.cloak[3] * (.57+.23*i),
                                           pose.thorax[2] * (.76-.19*i))))

        for side, sign in SIDES:
            left = side == "L"
            foot = pose.foot_l if left else pose.foot_r
            foot_yaw = rotation((0, 0, foot[4]))
            self.limb("thigh."+side, "shin."+side, "foot."+side,
                      Vector(foot[:3]), foot_yaw @ Vector((.094*sign, -1, 0)),
                      rotation((foot[3], 0, foot[4])), foot_yaw)

            hand = pose.hand_l if left else pose.hand_r
            palm = Vector(hand[:3])
            raised = min(1.0, max(0.0, (hand[2] - self.pos["chest"].z + .06)*1.8))
            self.place("shoulder."+side, chest @ rotation((0, -sign * 14*raised, -sign * 6*raised)))
            wrist = rotation(hand[3:])
            grip_rest = Vector((sign * .32, -.059, .828)) - self.head["hand."+side]
            self.limb("upper_arm."+side, "forearm."+side, "hand."+side,
                      palm - wrist @ grip_rest,
                      Vector(pose.elbow_l if left else pose.elbow_r),
                      wrist, rotation((0, 0, .45 * pose.thorax[2])))
            # Keep a relaxed wrist along the forearm on the free side.
            if (left and self.hero in (KNIGHT, CLERIC)) or (not left and self.hero == ARCHER):
                self.rot["hand."+side] = wrist.slerp(self.rot["forearm."+side], .73)

    def key_draw(self, frame):
        joint = self.arm.pose.bones["draw"]
        joint.location = (0, 0, 0)
        if self.clip_name == "attack_bow" and 3 <= frame <= 14:
            follow = {3: .13, 4: .68, 14: .12}.get(frame, 1)
            palm = self.pos["hand.R"] + self.rot["hand.R"] @ Vector((.003, -.052, -.071))
            to_palm = self.rot["hand.L"].inverted() @ (palm - self.pos["hand.L"])
            local = to_palm - (self.head["draw"] - self.head["hand.L"])
            joint.location = self.rest["draw"].inverted() @ local * follow
        joint.keyframe_insert("location", frame=frame, group="draw")

    def bake(self, frame, pose):
        self.solve(pose)
        if "draw" in self.rest:
            self.key_draw(frame)
        for bone in self.arm.pose.bones:
            name = bone.name
            if name not in self.rot or name == "root":
                continue
            axes = self.rest[name]
            q = axes.inverted() @ self.rot[bone.parent.name].inverted() @ self.rot[name] @ axes
            if name in self.prev_q and self.prev_q[name].dot(q) < 0:
                q.negate()
            self.prev_q[name] = q
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = q
            bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)
            if name == "hips":
                bone.location = axes.inverted() @ Vector(pose.pelvis[:3])
                bone.keyframe_insert("location", frame=frame, group=name)

    def clip(self, hero, name, samples):
        # Give Blender actions unique names in a four-hero library. The NLA
        # track name is the unprefixed public clip name used by Godot.
        action = bpy.data.actions.new(f"{hero} | {name}")
        self.clip_name = name
        animation = self.arm.animation_data_create()
        animation.action = action
        self.prev_q.clear()
        for frame, pose in samples:
            self.bake(frame, pose)
        animation.action = None
        track = animation.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 1, action)
        strip.name = name
        strip.extrapolation = "NOTHING"
        return action


def animate(arm, hero_id):
    """Build the nine Bloodveil clips. Export with GLTF animation mode NLA_TRACKS."""
    rig = Performance(arm, hero_id)
    actions = [rig.clip(hero_id, name, tween(keys)) for name, keys in accents(hero_id).items()]
    for name, frames in (("walk", 24), ("run", 18)):
        samples = ((i+1, gait(hero_id, (i % frames) / frames, name == "run")) for i in range(frames+1))
        actions.append(rig.clip(hero_id, name, samples))
    actions.append(rig.clip(hero_id, "idle", ((i+1, idle(hero_id, (i % 96)/96)) for i in range(0, 97, 3))))
    bpy.context.scene.frame_set(1)
    return actions
