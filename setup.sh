#!/bin/bash

# Checking to run as root
if [ "$EUID" -ne 0 ]; then 
  echo "Please run the script as root."
  exit 1
fi

echo "=== System setup ==="
echo ''

# --- REQUEST FOR DATA FROM THE USER ---

# 1. Root password
echo -e "Setting password for root:\n"
passwd root

echo ''

# 2. New user details
read -p "Enter the new user name: " NEW_USER
if [ -z "$NEW_USER" ]; then
    echo "Error: Username cannot be empty!"
    exit 1
fi

# Создаем пользователя, если он еще не существует
if id "$NEW_USER" &>/dev/null; then
    echo "User $NEW_USER already exists."
else
    # useradd -m создаёт пользователя И домашнюю директорию с правильными правами
    useradd -m -s /bin/bash "$NEW_USER"
    if [ $? -eq 0 ]; then
        echo "User $NEW_USER created successfully."
        echo "Home directory: /home/$NEW_USER"

    else
        echo "Error: Failed to create user $NEW_USER"
        exit 1
    fi
fi
# Запрашиваем пароль для нового пользователя через стандартную утилиту
echo -e "\nSetting password for user $NEW_USER:"
passwd "$NEW_USER"

echo ''

# Сначала проверяем, что sudo работает корректно
if [ -x /usr/bin/sudo ]; then
    # Проверяем права на sudo
    SUDO_PERMS=$(stat -c "%a %u %g" /usr/bin/sudo)
    if [ "$SUDO_PERMS" != "4755 0 0" ]; then
        echo "Fixing sudo permissions..."
        chown root:root /usr/bin/sudo
        chmod 4755 /usr/bin/sudo
    fi
else
    echo "Warning: sudo not found or not executable"
fi

# Добавление в группу sudo
if getent group sudo > /dev/null 2>&1; then
    usermod -aG sudo "$NEW_USER"
    echo "Added $NEW_USER to sudo group"
elif getent group wheel > /dev/null 2>&1; then
    usermod -aG wheel "$NEW_USER"
    echo "Added $NEW_USER to wheel group"
else
    echo "Warning: Neither sudo nor wheel group found"
fi
# --- DISK OPERATIONS ---

TARGET_PART="/dev/mmcblk1p2"
DISK="/dev/mmcblk1"
PART_NUM=2

# 1. Определяем тип ФС корня (если раздел смонтирован как /)
FS_TYPE=$(findmnt -n -o FSTYPE /)
if [[ -z "$FS_TYPE" ]]; then
    echo "Cannot determine filesystem type"
    exit 1
fi

# 2. Проверяем, что наш раздел — последний
parted "$DISK" unit s print -sm > /tmp/part.txt
capacity=$(awk -F':' 'NR==2 {print $2}' /tmp/part.txt | sed 's/s//')
last_part_num=$(awk -F':' 'NR>=3 {print $1}' /tmp/part.txt | tail -1)
if [[ "$last_part_num" != "$PART_NUM" ]]; then
    echo "ERROR: Partition $PART_NUM is not the last one on the disk"
    exit 1
fi

# 3. Получаем начальный сектор раздела
partstart=$(awk -F':' -v n="$PART_NUM" 'NR>=3 && $1==n {print $2}' /tmp/part.txt | sed 's/s//')
sectorsize=$(awk -F':' 'NR==2 {print $4}' /tmp/part.txt)

# 4. Вычисляем конечный сектор с выравниванием 16 MiB и запасом 1%
erase_block_sectors=$((16 * 1024 * 1024 / sectorsize))
lastsector=$((capacity * 99 / 100))
lastsector=$((lastsector - (lastsector % erase_block_sectors) - 1))

# 5. Расширяем таблицу разделов через fdisk (как в Armbian)
{
    echo d
    echo $PART_NUM
    echo n
    echo p
    echo $PART_NUM
    echo $partstart
    echo $lastsector
    echo w
} | fdisk "$DISK" 2>&1

# 6. Уведомляем ядро
partprobe "$DISK"
sleep 2

# 7. Расширяем файловую систему
case "$FS_TYPE" in
    ext4) resize2fs "$TARGET_PART" ;;
    xfs)  xfs_growfs / ;;
    btrfs) btrfs filesystem resize max / ;;
    *)    echo "Unsupported FS: $FS_TYPE"; exit 1 ;;
esac

if [ -d "/home/$NEW_USER" ]; then
  chown -R "$NEW_USER:$NEW_USER" "/home/$NEW_USER"
  echo "Fixed ownership of /home/$NEW_USER"
fi

# --- UUID UPDATE ---

echo "Checking UUID..."
NEW_UUID=$(blkid -s UUID -o value $TARGET_PARTITION)
OLD_UUID="604fa434-e5ce-4ac6-955c-9ae541cf830c"

if [ -z "$NEW_UUID" ]; then
    echo "Error: Unable to determine partition UUID!"
else
    if [ "$NEW_UUID" == "$OLD_UUID" ]; then
        echo "The UUID has not changed ($NEW_UUID), no file update is required."
    else
        echo "UUID changed to $NEW_UUID. Updating files..."

        # Update /etc/fstab
        if [ -f /etc/fstab ]; then
            sed -i "s/$OLD_UUID/$NEW_UUID/g" /etc/fstab
            echo "Updated /etc/fstab"
        fi

        # Update /boot/luminaEnv.txt
        if [ -f /boot/luminaEnv.txt ]; then
            sed -i "s/$OLD_UUID/$NEW_UUID/g" /boot/luminaEnv.txt
            echo "Updated /boot/luminaEnv.txt"
        fi
    fi
fi

if [ -d "/root/.config/" ]; then
  cp -r /root/.config /home/$NEW_USER
fi

if [ -f "/root/.bashrc" ]; then
  cp -r /root/.bashrc /home/$NEW_USER
fi

echo -e "\n--------------------------------------------------"
echo "Setup completed successfully!"
echo "User: $NEW_USER"
echo "It is recommended to reboot the system to apply all changes."
echo "--------------------------------------------------"

# --- WAITING FOR USER INPUT BEFORE DELETION ---

echo -e "\nPress any key to finish"
read -n 1 -s # -n 1 означает ждать только одного символа, -s скроет введенный символ

# Удаляем скрипт, только если он находится в /etc/profile.d/
if [ -f /etc/profile.d/setup.sh ]; then
    rm /etc/profile.d/setup.sh
    echo -e "\nSetup script removed."
else
    echo -e "\nScript was not in /etc/profile.d/, skipping removal."
fi

reboot
