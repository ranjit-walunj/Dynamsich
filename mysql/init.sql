-- MySQL initialization script for Magento 2

-- Create database (if not exists)
-- This is typically handled by MYSQL_DATABASE environment variable
-- But explicit creation ensures proper encoding

SET NAMES utf8mb4;

-- Create application user with proper privileges
-- User already created by environment variables, but we ensure permissions

-- Grant permissions
GRANT ALL PRIVILEGES ON magento.* TO 'magento'@'%' IDENTIFIED BY 'MagentoDb123!@#';
GRANT ALL PRIVILEGES ON magento.* TO 'magento'@'localhost' IDENTIFIED BY 'MagentoDb123!@#';

-- Flush privileges
FLUSH PRIVILEGES;

-- Verify database and tables
SELECT 'Magento 2 Database Initialization Complete' as status;
