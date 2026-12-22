# Графика фермы

Все рисунки фермы — собственные 3D-модели, собранные кодом и отрендеренные в Blender (модуль `bpy`).

```bash
pip install bpy pillow numpy opencv-python-headless   # Python 3.13
cd tools/farm3d
python3 run.py '.' 0 1          # рендер в out/ (~50 минут на двух ядрах; готовое пропускается)
python3 layout.py               # атласы, маска дорог и godot/scripts/ui/farm_layout.gd
```

- `models.py` — постройки (3 вида × 2 размера), домики; `models2.py` — деревья, животные, грядки, техника, украшения.
- `layout.py` — где что стоит: участки `Z`, запустение `RUIN`, дороги `roads`.
- Перерисовать один предмет: удалить `out/<имя>.png|json`, снова запустить `run.py '^имя$' 0 1` и `layout.py`.
