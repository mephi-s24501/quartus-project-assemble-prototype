### Прототип "ассемблера" командных проектов в один Quartus-проект

#### Для сборщиков

Вызвать скрипт `assemble.sh`, предварительно задав переменные в начале файла.

> [!NOTE]
> `assemble.sh` — это bash скрипт, ожидающий выполнение в среде GNU/Linux.

#### Для команд

Создать в корне командной папки файл `targets`.

`targets` — это манифест используемых файлов, сопоставляющий заданные сборщиками теги со списком файлов.
Пример тегов: rtl, tester и т.п..
Синтаксис тега:
```
tag=(
  file1
  file2
  ...
  fileN
)
```

Подобных тегов может быть определено несколько. На месте файлов допустимы shell-подстановки типа `src/*.vhd`.

[Пример `targets`](https://github.com/mephi-s24501/quartus-project-assemble-prototype/blob/6f8b1bf34bbff99245db02d137d3462ddda1cfff/teams/rs232rcv/targets).

##### Разрешение зависимостей

Зависимости файлов от местоположения других файлов в `targets` следует явно прописывать строчкой
```
dependency DEPENDANT DEPENDENCY TAG
```
где:
- `DEPENDANT` зависимый файл,
- `DEPENDENCY` файл-зависимость,
- `TAG` тег файла-зависимости.

[Пример использования зависимостей](https://github.com/mephi-s24501/quartus-project-assemble-prototype/blob/6f8b1bf34bbff99245db02d137d3462ddda1cfff/teams/command-display/targets#L1).

> [!NOTE]
> `targets` — это bash скрипт со всеми вытекающими. Теги определяются как массивы.
> Допустимо писать в targets произвольные shell-команды, например, для сборки необходимых артефактов.

#### Лицензия

[Beerware](https://ru.wikipedia.org/wiki/Beerware). Это относится к вам, Слава и Миша.
