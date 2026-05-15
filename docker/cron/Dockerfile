ARG PHP_IMAGE=magento2-php-fpm:8.3
FROM ${PHP_IMAGE}

USER root
COPY docker/cron/magento-cron-loop /usr/local/bin/magento-cron-loop
RUN chmod +x /usr/local/bin/magento-cron-loop

USER test-ssh
WORKDIR /var/www/magento
ENTRYPOINT []
CMD ["/usr/local/bin/magento-cron-loop"]
