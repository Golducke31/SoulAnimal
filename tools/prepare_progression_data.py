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


# Las 11 clases Legend of Mana: (key, display, WeaponClass enum,
#   base_damage, attack_speed_mult, reach, weak_combo, strong_combo, st_id)
#   combo = list of (anim_id, damage_mult, range_mult, impact_frame, stagger_mult, cooldown_mult, hitstop, is_heavy)
COMBO_CLASSES = [
    ("espada", "Espada", 0, 18, 1.00, 96,
     [("attack_side", 1.0, 1.0, 2, 0.15, 1.0, 0.0, False), ("combo2_side", 1.15, 1.05, 2, 0.25, 1.0, 0.0, False), ("combo3_side", 1.5, 1.35, 2, 0.55, 1.0, 0.02, False)],
     [("attack_side", 1.75, 1.30, 2, 0.80, 1.45, 0.05, True)], "st_filo_del_crepusculo"),
    ("espada_dos_manos", "Espada a dos manos", 1, 27, 0.74, 128,
     [("attack_side", 1.0, 1.15, 2, 0.35, 1.0, 0.02, False), ("combo3_side", 1.35, 1.45, 2, 0.65, 1.0, 0.03, False)],
     [("attack_side", 2.20, 1.55, 2, 1.10, 1.70, 0.07, True)], "st_iai_del_alba"),
    ("hacha", "Hacha", 2, 24, 0.82, 108,
     [("attack_side", 1.0, 1.05, 2, 0.40, 1.0, 0.02, False), ("combo2_side", 1.30, 1.20, 2, 0.60, 1.0, 0.03, False)],
     [("attack_side", 2.05, 1.35, 2, 0.95, 1.55, 0.06, True)], "st_henderrocas"),
    ("hacha_dos_manos", "Hacha a dos manos", 3, 33, 0.66, 140,
     [("attack_side", 1.0, 1.20, 2, 0.55, 1.0, 0.03, False), ("combo3_side", 1.40, 1.50, 2, 0.85, 1.0, 0.04, False)],
     [("attack_side", 2.40, 1.60, 2, 1.25, 1.80, 0.08, True)], "st_terremoto"),
    ("martillo", "Martillo", 4, 30, 0.70, 112,
     [("attack_side", 1.0, 1.10, 2, 0.60, 1.0, 0.04, False), ("combo3_side", 1.45, 1.40, 2, 0.90, 1.0, 0.05, False)],
     [("attack_side", 2.35, 1.50, 2, 1.30, 1.75, 0.09, True)], "st_corazon_de_piedra"),
    ("lanza", "Lanza", 5, 21, 0.95, 156,
     [("attack_side", 1.0, 1.25, 2, 0.25, 1.0, 0.01, False), ("combo2_side", 1.20, 1.35, 2, 0.35, 1.0, 0.02, False)],
     [("attack_side", 1.90, 1.60, 2, 0.70, 1.45, 0.05, True)], "st_aguja_de_la_cascada"),
    ("baston", "Bastón", 6, 15, 1.05, 132,
     [("attack_side", 1.0, 1.15, 2, 0.20, 1.0, 0.0, False), ("combo2_side", 1.15, 1.25, 2, 0.30, 1.0, 0.01, False)],
     [("attack_side", 1.70, 1.45, 2, 0.65, 1.40, 0.04, True)], "st_susurro_de_musgo"),
    ("guantes", "Guantes", 7, 16, 1.25, 78,
     [("attack_side", 1.0, 0.95, 2, 0.12, 1.0, 0.0, False), ("combo2_side", 1.10, 0.95, 2, 0.15, 1.0, 0.0, False), ("combo3_side", 1.35, 1.05, 2, 0.30, 1.0, 0.02, False)],
     [("attack_side", 1.80, 1.10, 2, 0.60, 1.35, 0.05, True)], "st_puno_del_trueno"),
    ("mangual", "Mangual", 8, 22, 0.88, 126,
     [("attack_side", 1.0, 1.20, 2, 0.30, 1.0, 0.02, False), ("combo3_side", 1.35, 1.40, 2, 0.50, 1.0, 0.03, False)],
     [("attack_side", 2.00, 1.50, 2, 0.85, 1.55, 0.06, True)], "st_orbita_de_chispas"),
    ("daga", "Daga", 9, 13, 1.18, 82,
     [("attack_side", 1.0, 0.95, 2, 0.10, 1.0, 0.0, False), ("combo2_side", 1.15, 1.0, 2, 0.15, 1.0, 0.0, False), ("combo3_side", 1.45, 1.25, 2, 0.35, 1.0, 0.01, False)],
     [("attack_side", 1.65, 1.20, 2, 0.50, 1.30, 0.03, True)], "st_sombra_gemela"),
    ("arco", "Arco", 10, 15, 1.10, 210,
     [("attack_side", 1.0, 1.0, 2, 0.10, 1.0, 0.0, False), ("combo2_side", 1.10, 1.0, 2, 0.12, 1.0, 0.0, False)],
     [("attack_side", 1.75, 1.0, 2, 0.35, 1.40, 0.02, True)], "st_lluvia_de_saetas"),
]


def weapon_class(key, display, cls_enum, base, spd, reach, weak, strong, st_id):
    n_subs = len(weak) + len(strong)
    steps = 2 + n_subs
    t = (
        f'[gd_resource type="Resource" script_class="SHWeaponData" load_steps={steps} format=3]\n\n'
        f'[ext_resource type="Script" path="{SCRIPTS}weapon_data.gd" id="1"]\n'
        f'[ext_resource type="Script" path="{SCRIPTS}combo_step.gd" id="2"]\n\n'
    )
    idx = 0
    for group in (weak, strong):
        for step in group:
            t += f'[sub_resource type="Resource" id="c{idx}"]\nscript = ExtResource("2")\n'
            t += (f'anim_id = "{step[0]}"\ndamage_mult = {step[1]}\nrange_mult = {step[2]}\n'
                  f'impact_frame = {step[3]}\nstagger_mult = {step[4]}\ncooldown_mult = {step[5]}\n'
                  f'hitstop = {step[6]}\nis_heavy = {"true" if step[7] else "false"}\n\n')
            idx += 1
    t += "[resource]\n" + 'script = ExtResource("1")\n'
    t += f'id = "{key}"\ndisplay_name = "{display}"\nweapon_class = {cls_enum}\n'
    t += f"base_damage = {base}\nattack_speed_mult = {spd}\nreach = {reach}\n"
    t += f'st_ids = ["{st_id}"]\n'
    w_refs = ", ".join(f'SubResource("c{i}")' for i in range(len(weak)))
    s_refs = ", ".join(f'SubResource("c{i}")' for i in range(len(weak), len(weak) + len(strong)))
    t += f"weak_combo = [{w_refs}]\nstrong_combo = [{s_refs}]\n"
    write(ROOT / "data" / "weapon_classes" / f"{key}.tres", t)


# Fase 3: habilidades equipables (2 slots) + combinaciones.
# (id, display, slot, kind, input_action, state_id, combine_with, combined_id, cooldown, key_pose)
ABILITIES = [
    ("paso_de_brasa", "Paso de Brasa", 0, 2, "sh_innate", "innate", "tajo_de_la_cazadora", "embestida_de_colmillo", 5.0, ""),
    ("salto_de_viento", "Salto de Viento", 0, 0, "salto", "jump", "agacharse", "salto_alto", 0.0, ""),
    ("tajo_de_la_cazadora", "Tajo de la Cazadora", 1, 2, "sh_weapon", "weapon_skill", "", "", 4.4, ""),
    ("rodar_de_niebla", "Rodar de Niebla", 1, 0, "sh_dash", "dash", "", "", 1.5, ""),
    ("guardia_de_raiz", "Guardia de Raíz", 1, 1, "sh_guard", "guard", "", "", 0.0, ""),
    ("agacharse", "Agacharse", 1, 1, "sh_crouch", "crouch", "", "", 0.0, ""),
    ("embestida_de_colmillo", "Embestida de Colmillo", 1, 3, "sh_innate", "lunge", "", "", 6.0, ""),
    ("retirada_del_zorro", "Retirada del Zorro", 1, 3, "sh_dash", "backroll", "", "", 2.0, ""),
    ("salto_alto", "Salto Alto", 0, 3, "salto", "high_jump", "", "", 0.0, "haniko_salto_subida"),
]


def ability(aid, display, slot, kind, action, state_id, combine_with, combined_id, cooldown, key_pose):
    t = res_header("SHAbilityData", "ability_data.gd")
    t += f'id = "{aid}"\ndisplay_name = "{display}"\nslot = {slot}\nkind = {kind}\n'
    t += f'input_action = "{action}"\nstate_id = "{state_id}"\n'
    t += f'combine_with = "{combine_with}"\ncombined_ability_id = "{combined_id}"\n'
    t += f"cooldown = {cooldown}\nkey_pose = \"{key_pose}\"\n"
    write(ROOT / "data" / "abilities" / f"{aid}.tres", t)


# Fase 4: una ST por clase de arma, con requisitos de weapon_xp + ability_xp.
# (st_id, display, WeaponClass enum, req_weapon_xp, req_ability_id, req_ability_xp, description)
ST_ENTRIES = [
    ("st_iai_del_alba", "Iai del Alba", 0, 10, "embestida_de_colmillo", 5, "Estocada relámpago de espada"),
    ("st_filo_del_crepusculo", "Filo del Crepúsculo", 1, 10, "embestida_de_colmillo", 5, "Tajo de espada a dos manos"),
    ("st_henderrocas", "Henderrocas", 2, 12, "guardia_de_raiz", 4, "Hachazo que parte la tierra"),
    ("st_terremoto", "Terremoto", 3, 14, "guardia_de_raiz", 6, "Golpe sísmico de hacha pesada"),
    ("st_corazon_de_piedra", "Corazón de Piedra", 4, 12, "guardia_de_raiz", 6, "Martillazo con aura de jade"),
    ("st_aguja_de_la_cascada", "Aguja de la Cascada", 5, 10, "embestida_de_colmillo", 6, "Lanza perforante con estela de agua"),
    ("st_susurro_de_musgo", "Susurro de Musgo", 6, 10, "retirada_del_zorro", 4, "Espiral de esporas del bastón"),
    ("st_puno_del_trueno", "Puño del Trueno", 7, 14, "agacharse", 5, "Gancho de puños con chispa coral"),
    ("st_orbita_de_chispas", "Órbita de Chispas", 8, 12, "salto_alto", 6, "Mangual en órbita de brasas"),
    ("st_sombra_gemela", "Sombra Gemela", 9, 10, "retirada_del_zorro", 6, "Daga con afterimage desdoblado"),
    ("st_lluvia_de_saetas", "Lluvia de Saetas", 10, 12, "salto_alto", 4, "Abanico de flechas luminosas"),
]


def st_unlock(st_id, display, cls_enum, req_wxp, req_aid, req_axp, desc):
    t = res_header("SHSTData", "st_data.gd")
    t += f'id = "{st_id}"\ndisplay_name = "{display}"\nweapon_class = {cls_enum}\n'
    t += f'req_weapon_xp = {req_wxp}\nreq_ability_id = "{req_aid}"\nreq_ability_xp = {req_axp}\n'
    t += f'description = "{desc}"\n'
    write(ROOT / "data" / "st" / f"{st_id}.tres", t)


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

    # 11 clases canónicas de Legend of Mana con combos débil/fuerte y ST.
    for entry in COMBO_CLASSES:
        weapon_class(*entry)

    # Fase 3: habilidades equipables y combinaciones.
    for entry in ABILITIES:
        ability(*entry)

    # Fase 4: ST desbloqueables por weapon_xp + ability_xp.
    for entry in ST_ENTRIES:
        st_unlock(*entry)

    loot("rabbit_loot", 8, [("xp_crystal", 10, 1, 2, 6), ("rare_shard", 2, 1, 1, 14)])
    loot("boar_loot", 14, [("xp_crystal", 10, 2, 3, 8), ("rare_shard", 3, 1, 1, 20)])


if __name__ == "__main__":
    main()