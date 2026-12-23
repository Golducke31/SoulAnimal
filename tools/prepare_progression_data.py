#!/usr/bin/env python3
"""Write the progression Resources (.tres) editable from the Godot Inspector.

Outputs:
  data/modes/modo_exploracion.tres, modo_oleadas.tres   (SHGameModeConfig)
  data/weapons/*.tres                                    (SHWeaponData)
  data/loot/rabbit_loot.tres, boar_loot.tres             (SHLootTable)
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = "res://scripts/soulhunters/"


def res_header(script_class, script_file, load_steps=2):
    return (
        f'[gd_resource type="Resource" script_class="{script_class}" load_steps={load_steps} format=3]\n\n'
        f'[ext_resource type="Script" path="{SCRIPTS}{script_file}" id="1"]\n\n'
        "[resource]\n"
        'script = ExtResource("1")\n'
    )


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    print("wrote", path.relative_to(ROOT))


def mode(mode_id, tokens, xp, drop, hp, dmg, respawn, persist, build):
    t = res_header("SHGameModeConfig", "game_mode_config.gd")
    t += f'mode_id = "{mode_id}"\n'
    t += f"max_attack_tokens = {tokens}\n"
    t += f"xp_mult = {xp}\ndrop_mult = {drop}\nenemy_hp_mult = {hp}\nenemy_dmg_mult = {dmg}\n"
    t += f"respawn_on_reenter = {'true' if respawn else 'false'}\n"
    t += f"persistent_progress = {'true' if persist else 'false'}\n"
    t += f"use_persistent_build = {'true' if build else 'false'}\n"
    write(ROOT / "data" / "modes" / f"modo_{mode_id}.tres", t)


CAT = {"espada": 0, "hacha": 1, "martillo": 2, "cuchillo": 3, "arco": 4, "ballesta": 5, "pistola": 6, "espiritual": 7}


def weapon(wid, name, cat, base, spd, crit, s_str, s_vit, s_agi, s_lck, s_sol):
    t = res_header("SHWeaponData", "weapon_data.gd")
    t += f'id = "{wid}"\ndisplay_name = "{name}"\ncategory = {CAT[cat]}\n'
    t += f"base_damage = {base}\nattack_speed_mult = {spd}\ncrit_bonus = {crit}\n"
    t += f"scale_str = {s_str}\nscale_vit = {s_vit}\nscale_agi = {s_agi}\nscale_lck = {s_lck}\nscale_sol = {s_sol}\n"
    write(ROOT / "data" / "weapons" / f"{wid}.tres", t)


def loot(name, guaranteed, entries):
    # entries: list of (item_id, weight, min, max, xp)
    steps = 2 + len(entries)
    t = (
        f'[gd_resource type="Resource" script_class="SHLootTable" load_steps={steps} format=3]\n\n'
        f'[ext_resource type="Script" path="{SCRIPTS}loot_table.gd" id="1"]\n'
        f'[ext_resource type="Script" path="{SCRIPTS}loot_entry.gd" id="2"]\n\n'
    )
    for i, e in enumerate(entries):
        t += f'[sub_resource type="Resource" id="e{i}"]\nscript = ExtResource("2")\n'
        t += f'item_id = "{e[0]}"\nweight = {e[1]}\nmin_count = {e[2]}\nmax_count = {e[3]}\nxp_value = {e[4]}\n\n'
    t += "[resource]\n" + 'script = ExtResource("1")\n'
    refs = ", ".join(f'SubResource("e{i}")' for i in range(len(entries)))
    t += f"entries = Array[Resource]([{refs}])\n" if False else f"entries = [{refs}]\n"
    t += f"guaranteed_xp = {guaranteed}\n"
    write(ROOT / "data" / "loot" / f"{name}.tres", t)


def main():
    mode("exploracion", 2, 1.0, 1.0, 1.0, 1.0, True, True, True)
    mode("oleadas", 1, 1.25, 1.2, 1.15, 1.1, True, False, False)

    # Armas iniciales legacy (escalado suave, mult/crit neutros para conservar
    # el equilibrio de combate previo) + ejemplos por arquetipo.
    weapon("iron_knife", "Cuchillo de hierro", "cuchillo", 13, 1.0, 0.0, 0.6, 0.0, 0.4, 0.2, 0.0)
    weapon("bone_blade", "Hoja curva de hueso", "cuchillo", 16, 1.0, 0.0, 0.8, 0.0, 0.3, 0.2, 0.0)
    weapon("spirit_fang", "Daga de colmillo espiritual", "espiritual", 14, 1.0, 0.0, 0.3, 0.0, 0.3, 0.2, 0.6)
    weapon("espada_inicial", "Espada de cazadora", "espada", 18, 1.0, 0.05, 1.0, 0.2, 0.3, 0.1, 0.0)
    weapon("hacha_str_vit", "Hacha de raiz", "hacha", 26, 0.8, 0.0, 1.4, 0.8, 0.0, 0.0, 0.0)
    weapon("martillo_str_vit", "Martillo de guardian", "martillo", 30, 0.7, 0.0, 1.6, 1.0, 0.0, 0.0, 0.0)
    weapon("arco_agi_lck", "Arco de brisa", "arco", 15, 1.1, 0.10, 0.2, 0.0, 1.2, 0.8, 0.0)
    weapon("pistola_agi_lck", "Pistola de chispa", "pistola", 17, 1.05, 0.12, 0.2, 0.0, 1.1, 0.9, 0.0)
    weapon("ballesta_agi", "Ballesta de musgo", "ballesta", 22, 0.85, 0.08, 0.4, 0.0, 1.0, 0.4, 0.0)

    loot("rabbit_loot", 8, [("xp_crystal", 10, 1, 2, 6), ("rare_shard", 2, 1, 1, 14)])
    loot("boar_loot", 14, [("xp_crystal", 10, 2, 3, 8), ("rare_shard", 3, 1, 1, 20)])


if __name__ == "__main__":
    main()