user=$(whoami)

sudo su <<EOF
. $CANGJIE_HOME/envsetup.sh
cjpm clean
# cjpm test --coverage src/smtp
# for package in src/*; do
#     if [ -d "\$package" -a "\$package" != src/smtp ]; then
#         cjpm test --coverage \$package
#     fi
# done
# cjpm test --coverage src
cjcov --html-details -e *_test.cj --output cov_html
cjpm clean
chown -R $user cov_html
EOF
