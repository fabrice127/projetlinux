#!/bin/bash

HOME_FS="/home"
DATA_FS="/data"

HOME_SOFT=500000       # 500 Mo
HOME_HARD=700000       # 700 Mo
HOME_GRACE_DAYS=7      # 7 jours pour /home

DATA_INODE_SOFT=10000  # nombre de fichiers
DATA_INODE_HARD=12000  # nombre de fichiers

FSTAB="/etc/fstab"

echo "Configuration AUTOMATIQUE des quotas"

echo "Modificatiion du fichier  /etc/fstab"

# Ajouter les options usrquota,grpquota à /home
sed -i "\|$HOME_FS| s/defaults/defaults,usrquota,grpquota/" $FSTAB

# Ajouter les options de quotas inode à /data
sed -i "\|$DATA_FS| s/defaults/defaults,usrjquota=aquota.user,jqfmt=vfsv1,jquota=aquota.group/" $FSTAB

echo " /etc/fstab mis à jour."


echo "Remontage de $HOME_FS et $DATA_FS..."
mount -o remount $HOME_FS
mount -o remount $DATA_FS
echo "Partitions remontées."

echo "Initialisation des quotas sur /home"
quotacheck -cum $HOME_FS
quotacheck -cug $HOME_FS
quotaon -v $HOME_FS

echo "Initialisation des quotas sur /data (inodes)"
quotacheck -F vfsv1 -cum $DATA_FS
quotacheck -F vfsv1 -cug $DATA_FS
quotaon -v $DATA_FS

echo " Application des quotas à tous les utilisateurs..."

# /home quotas blocs
for u in $(cut -d: -f1 /etc/passwd); do
    setquota -u $u $HOME_SOFT $HOME_HARD 0 0 $HOME_FS
done

# délai de grâce 7 jours
GRACE_SECONDS=$((HOME_GRACE_DAYS * 86400))
setquota -t $GRACE_SECONDS $GRACE_SECONDS $HOME_FS


echo "Application des quotas INODES aux utilisateurs sur /data..."
for u in $(cut -d: -f1 /etc/passwd); do
    setquota -u $u 0 0 $DATA_INODE_SOFT $DATA_INODE_HARD $DATA_FS
done

echo "applcation du quota INODES aux groupes sur /DATA"
for G in $(cut -d: -f1 /etc/group); do
    setquota -g $G 0 0 $DATA_INODE_SOFT $DATA_INODE_HARD $DATA_FS
done



ADMIN="admin@example.com"
PARTITIONS="/home /data"
HOSTNAME=$(hostaname)

REPORT="/tmp/quota_report.txt"
> $REPORT

echo "=== Rapport de quotas ($(date)) ===" >> $REPORT

for PART in $PARTITIONS; do
    echo -e "\n--- Quotas sur $PART ---" >> $REPORT
    repquota $PART >> $REPORT
done

# Analyse des dépassements
while read -r line; do
    USER=$(echo $line | awk '{print $1}')
    FS=$(echo $line | awk '{print $2}')
    BLOCKS=$(echo $line | awk '{print $3}')
    SOFT=$(echo $line | awk '{print $4}')
    HARD=$(echo $line | awk '{print $5}')
    INODES=$(echo $line | awk '{print $6}')
    ISOFT=$(echo $line | awk '{print $7}')
    IHARD=$(echo $line | awk '{print $8}')
    GRACE=$(echo $line | awk '{print $9}')

    # Vérifie si soft ou hard dépassé
    SOFT_EXPIRED=false
    if [[ "$BLOCKS" -ge "$SOFT" && "$SOFT" -gt 0 ]]; then
        if [[ "$GRACE" == "expired" ]]; then
            SOFT_EXPIRED=true
        else
            DAYS_LEFT=$(echo "$GRACE" | sed 's/days//')
            if [[ "$DAYS_LEFT" -le 0 ]]; then
                SOFT_EXPIRED=true
            fi
        fi
    fi

    # Condition d’alerte :
    # - si dépassement hard
    # - ou dépassement soft avec grace expirée
    if [[ "$BLOCKS" -ge "$HARD" && "$HARD" -gt 0 ]] || \
       [[ "$SOFT_EXPIRED" == true ]] || \
       [[ "$INODES" -ge "$IHARD" && "$IHARD" -gt 0 ]]; then

        echo "Utilisateur $USER dépasse ses quotas sur $FS (grace expirée ou hard)" >> $REPORT
        mail -s "Alerte quota pour $USER" $USER@$HOSTNAME,$ADMIN < $REPORT
    fi
done < <(repquota -u /home; repquota -u /data)

# Envoi du rapport global à l’admin
mail -s "Rapport quotidien des quotas" $ADMIN < $REPORT
