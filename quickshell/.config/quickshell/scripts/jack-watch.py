#!/usr/bin/env python3
"""Switch PipeWire ports when a 3.5mm jack is plugged or unplugged.

Combo jacks (e.g. Dell ALC3204) only expose a 'Headphone Mic Jack' control, which
alsa-card-profile maps to availability 'unknown', so WirePlumber never moves off the
speakers / internal mic. This listens to the ALSA jack controls directly.
"""

import ctypes as C
import glob
import json
import re
import subprocess
import threading
import time

asound = C.CDLL("libasound.so.2")
asound.snd_ctl_event_elem_get_name.restype = C.c_char_p
asound.snd_ctl_elem_list_get_name.restype = C.c_char_p

SND_CTL_EVENT_ELEM = 0
SND_CTL_EVENT_MASK_VALUE = 1
SND_CTL_EVENT_MASK_REMOVE = 0xFFFFFFFF

HEADPHONE_JACKS = ("Headphone Jack", "Front Headphone Jack", "Headphone Mic Jack", "Headset Mic Jack")
MIC_JACKS = ("Headset Mic Jack", "Mic Jack", "Front Mic Jack")
EXTERNAL = re.compile(r"headphone|headset|front-mic|analog-input-mic$")


def log(msg):
    print(msg, flush=True)


def read_jacks(handle):
    lst = C.c_void_p()
    asound.snd_ctl_elem_list_malloc(C.byref(lst))
    asound.snd_ctl_elem_list(handle, lst)
    count = asound.snd_ctl_elem_list_get_count(lst)
    asound.snd_ctl_elem_list_alloc_space(lst, count)
    asound.snd_ctl_elem_list(handle, lst)

    elem_id = C.c_void_p()
    value = C.c_void_p()
    asound.snd_ctl_elem_id_malloc(C.byref(elem_id))
    asound.snd_ctl_elem_value_malloc(C.byref(value))

    jacks = {}
    for i in range(count):
        name = asound.snd_ctl_elem_list_get_name(lst, i).decode()
        if not name.endswith(" Jack") or "Phantom" in name or "HDMI" in name:
            continue
        asound.snd_ctl_elem_list_get_id(lst, i, elem_id)
        asound.snd_ctl_elem_value_set_id(value, elem_id)
        if asound.snd_ctl_elem_read(handle, value) == 0:
            jacks[name] = bool(asound.snd_ctl_elem_value_get_boolean(value, 0))

    asound.snd_ctl_elem_value_free(value)
    asound.snd_ctl_elem_id_free(elem_id)
    asound.snd_ctl_elem_list_free_space(lst)
    asound.snd_ctl_elem_list_free(lst)
    return jacks


def pactl_json(kind):
    try:
        out = subprocess.run(["pactl", "-f", "json", "list", kind], capture_output=True, text=True, timeout=5).stdout
        return json.loads(out)
    except (subprocess.SubprocessError, json.JSONDecodeError):
        return []


def pick_port(ports, want_external):
    usable = [p for p in ports if p.get("availability") != "not available"
              and bool(EXTERNAL.search(p["name"])) == want_external]
    return max(usable, key=lambda p: p.get("priority", 0), default=None)


def apply(card, plugged, has_mic):
    for kind, set_port, set_default in (("sinks", "set-sink-port", "set-default-sink"),
                                        ("sources", "set-source-port", "set-default-source")):
        want_external = plugged and (kind == "sinks" or has_mic)
        for dev in pactl_json(kind):
            if dev.get("properties", {}).get("alsa.card") != str(card) or dev["name"].endswith(".monitor"):
                continue
            port = pick_port(dev.get("ports", []), want_external)
            if not port:
                continue
            if port["name"] != dev.get("active_port"):
                subprocess.run(["pactl", set_port, dev["name"], port["name"]])
                log(f"card{card}: {dev['name']} -> {port['name']}")
            if plugged and want_external:
                subprocess.run(["pactl", set_default, dev["name"]])


def watch(card):
    handle = C.c_void_p()
    if asound.snd_ctl_open(C.byref(handle), f"hw:{card}".encode(), 0) < 0:
        return
    if not any(name in read_jacks(handle) for name in HEADPHONE_JACKS):
        asound.snd_ctl_close(handle)
        return

    asound.snd_ctl_subscribe_events(handle, 1)
    event = C.c_void_p()
    asound.snd_ctl_event_malloc(C.byref(event))
    last = None

    while True:
        if asound.snd_ctl_wait(handle, -1) < 0 or asound.snd_ctl_read(handle, event) < 0:
            time.sleep(1)
            continue
        if asound.snd_ctl_event_get_type(event) != SND_CTL_EVENT_ELEM:
            continue
        mask = asound.snd_ctl_event_elem_get_mask(event)
        if mask == SND_CTL_EVENT_MASK_REMOVE or not mask & SND_CTL_EVENT_MASK_VALUE:
            continue
        if not asound.snd_ctl_event_elem_get_name(event).decode().endswith(" Jack"):
            continue

        # The plug bounces and the codec retasks pins right after insertion.
        time.sleep(0.4)
        jacks = read_jacks(handle)
        plugged = any(jacks.get(n) for n in HEADPHONE_JACKS)
        mic_jacks = [n for n in MIC_JACKS if n in jacks]
        has_mic = any(jacks[n] for n in mic_jacks) if mic_jacks else plugged
        if (plugged, has_mic) == last:
            continue
        last = (plugged, has_mic)
        log(f"card{card}: plugged={plugged} mic={has_mic}")
        apply(card, plugged, has_mic)


def main():
    cards = sorted(int(p.rsplit("controlC", 1)[1]) for p in glob.glob("/dev/snd/controlC*"))
    threads = [threading.Thread(target=watch, args=(c,), daemon=True) for c in cards]
    for t in threads:
        t.start()
    for t in threads:
        t.join()


if __name__ == "__main__":
    main()
