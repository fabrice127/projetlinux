#!/bin/bash
echo "Content-type: text/html"
echo ""

IP=$(hostname -I | awk '{print $1}')
DEB_DIR="/var/cache/apt/archives"

echo "<html>"
echo "<head>"
echo "  <title>Dépôt local APT</title>"
echo "  <meta charset=\"UTF-8\">"
echo "</head>"
echo "<body>"
echo "<h1>Dépôt local APT</h1>"

echo "<p>Ajoutez ce dépôt sur une autre machine :</p>"
echo "<pre>deb http://$IP/deb ./</pre>"

echo "<h2>Fichiers disponibles :</h2>"
echo "<ul>"

# Liste des .deb
if ls $DEB_DIR/*.deb >/dev/null 2>&1; then
    for f in $DEB_DIR/*.deb; do
        fname=$(basename "$f")
        echo "<li><a href=\"/deb/$fname\">$fname</a></li>"
    done
else
    echo "<li><i>Aucun fichier .deb disponible</i></li>"
fi

# Fichier Packages.gz
if [ -f "/var/www/html/deb/Packages.gz" ]; then
    echo "<li><a href=\"/deb/Packages.gz\">Packages.gz (index)</a></li>"
else
    echo "<li><i>Packages.gz non trouvé – générez-le avec :</i> <br>"
    echo "<pre>dpkg-scanpackages /var/cache/apt/archives /dev/null | gzip -9c > /var/www/html/deb/Packages.gz</pre></li>"
fi

echo "</ul>"
echo "</body>"
echo "</html>"
