-- ============================================
-- Jambonz Database Schema
-- Запустите этот скрипт на вашей MySQL VM
-- ============================================

-- Создание базы данных
CREATE DATABASE IF NOT EXISTS jambones CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- Создание пользователя (измените пароль!)
CREATE USER IF NOT EXISTS 'jambones'@'%' IDENTIFIED BY 'Simple#123!';
GRANT ALL PRIVILEGES ON jambones.* TO 'jambones'@'%';
FLUSH PRIVILEGES;

USE jambones;

SET FOREIGN_KEY_CHECKS=0;

-- Service Providers
CREATE TABLE IF NOT EXISTS service_providers
(
service_provider_sid CHAR(36) NOT NULL UNIQUE,
name VARCHAR(64) NOT NULL UNIQUE,
description VARCHAR(255),
root_domain VARCHAR(128) UNIQUE,
registration_hook_sid CHAR(36),
ms_teams_fqdn VARCHAR(255),
PRIMARY KEY (service_provider_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Webhooks
CREATE TABLE IF NOT EXISTS webhooks
(
webhook_sid CHAR(36) NOT NULL UNIQUE,
url VARCHAR(1024) NOT NULL,
method ENUM("GET","POST") NOT NULL DEFAULT 'POST',
username VARCHAR(255),
password VARCHAR(255),
PRIMARY KEY (webhook_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Applications
CREATE TABLE IF NOT EXISTS applications
(
application_sid CHAR(36) NOT NULL UNIQUE,
name VARCHAR(64) NOT NULL,
service_provider_sid CHAR(36),
account_sid CHAR(36),
call_hook_sid CHAR(36),
call_status_hook_sid CHAR(36),
messaging_hook_sid CHAR(36),
app_json TEXT,
speech_synthesis_vendor VARCHAR(64) NOT NULL DEFAULT 'google',
speech_synthesis_language VARCHAR(12) NOT NULL DEFAULT 'en-US',
speech_synthesis_voice VARCHAR(256),
speech_synthesis_label VARCHAR(64),
speech_recognizer_vendor VARCHAR(64) NOT NULL DEFAULT 'google',
speech_recognizer_language VARCHAR(64) NOT NULL DEFAULT 'en-US',
speech_recognizer_label VARCHAR(64),
use_for_fallback_speech BOOLEAN DEFAULT false,
fallback_speech_synthesis_vendor VARCHAR(64),
fallback_speech_synthesis_language VARCHAR(12),
fallback_speech_synthesis_voice VARCHAR(256),
fallback_speech_synthesis_label VARCHAR(64),
fallback_speech_recognizer_vendor VARCHAR(64),
fallback_speech_recognizer_language VARCHAR(64),
fallback_speech_recognizer_label VARCHAR(64),
created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
record_all_calls BOOLEAN NOT NULL DEFAULT false,
PRIMARY KEY (application_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Accounts
CREATE TABLE IF NOT EXISTS accounts
(
account_sid CHAR(36) NOT NULL UNIQUE,
name VARCHAR(64) NOT NULL,
sip_realm VARCHAR(132) UNIQUE,
service_provider_sid CHAR(36) NOT NULL,
registration_hook_sid CHAR(36),
queue_event_hook_sid CHAR(36),
device_calling_application_sid CHAR(36),
is_active BOOLEAN NOT NULL DEFAULT true,
created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
plan_type ENUM('trial','free','paid') NOT NULL DEFAULT 'trial',
stripe_customer_id VARCHAR(56),
webhook_secret VARCHAR(36) NOT NULL,
disable_cdrs BOOLEAN NOT NULL DEFAULT 0,
trial_end_date DATETIME,
deactivated_reason VARCHAR(255),
device_to_call_ratio INTEGER NOT NULL DEFAULT 5,
subspace_client_id VARCHAR(255),
subspace_client_secret VARCHAR(255),
subspace_sip_teleport_id VARCHAR(255),
subspace_sip_teleport_destinations VARCHAR(255),
siprec_hook_sid CHAR(36),
record_all_calls BOOLEAN NOT NULL DEFAULT false,
record_format VARCHAR(16) NOT NULL DEFAULT 'mp3',
bucket_credential VARCHAR(8192),
enable_debug_log BOOLEAN NOT NULL DEFAULT false,
PRIMARY KEY (account_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- VoIP Carriers
CREATE TABLE IF NOT EXISTS voip_carriers
(
voip_carrier_sid CHAR(36) NOT NULL UNIQUE,
name VARCHAR(64) NOT NULL,
description VARCHAR(255),
account_sid CHAR(36),
service_provider_sid CHAR(36),
application_sid CHAR(36),
e164_leading_plus BOOLEAN NOT NULL DEFAULT false,
requires_register BOOLEAN NOT NULL DEFAULT false,
register_username VARCHAR(64),
register_sip_realm VARCHAR(64),
register_password VARCHAR(64),
tech_prefix VARCHAR(16),
inbound_auth_username VARCHAR(64),
inbound_auth_password VARCHAR(64),
diversion VARCHAR(32),
is_active BOOLEAN NOT NULL DEFAULT true,
created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
smpp_system_id VARCHAR(255),
smpp_password VARCHAR(64),
smpp_enquire_link_interval INTEGER DEFAULT 0,
smpp_inbound_system_id VARCHAR(255),
smpp_inbound_password VARCHAR(64),
register_from_user VARCHAR(128),
register_from_domain VARCHAR(255),
register_public_ip_in_contact BOOLEAN NOT NULL DEFAULT false,
register_status VARCHAR(4096),
PRIMARY KEY (voip_carrier_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- SIP Gateways
CREATE TABLE IF NOT EXISTS sip_gateways
(
sip_gateway_sid CHAR(36),
ipv4 VARCHAR(128) NOT NULL,
netmask INTEGER NOT NULL DEFAULT 32,
port INTEGER,
inbound BOOLEAN NOT NULL,
outbound BOOLEAN NOT NULL,
voip_carrier_sid CHAR(36) NOT NULL,
is_active BOOLEAN NOT NULL DEFAULT 1,
send_options_ping BOOLEAN NOT NULL DEFAULT 0,
use_sips_scheme BOOLEAN NOT NULL DEFAULT 0,
pad_crypto BOOLEAN NOT NULL DEFAULT 0,
protocol ENUM('udp','tcp','tls', 'tls/srtp') DEFAULT 'udp',
PRIMARY KEY (sip_gateway_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Phone Numbers
CREATE TABLE IF NOT EXISTS phone_numbers
(
phone_number_sid CHAR(36) UNIQUE,
number VARCHAR(132) NOT NULL,
voip_carrier_sid CHAR(36),
account_sid CHAR(36),
application_sid CHAR(36),
service_provider_sid CHAR(36),
PRIMARY KEY (phone_number_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Call Routes
CREATE TABLE IF NOT EXISTS call_routes
(
call_route_sid CHAR(36) NOT NULL UNIQUE,
priority INTEGER NOT NULL,
account_sid CHAR(36) NOT NULL,
regex VARCHAR(255) NOT NULL,
application_sid CHAR(36) NOT NULL,
PRIMARY KEY (call_route_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Speech Credentials
CREATE TABLE IF NOT EXISTS speech_credentials
(
speech_credential_sid CHAR(36) NOT NULL UNIQUE,
service_provider_sid CHAR(36),
account_sid CHAR(36),
vendor VARCHAR(32) NOT NULL,
credential VARCHAR(8192) NOT NULL,
use_for_tts BOOLEAN DEFAULT true,
use_for_stt BOOLEAN DEFAULT true,
last_used DATETIME,
last_tested DATETIME,
tts_tested_ok BOOLEAN,
stt_tested_ok BOOLEAN,
created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
label VARCHAR(64),
PRIMARY KEY (speech_credential_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- System Information
CREATE TABLE IF NOT EXISTS system_information
(
domain_name VARCHAR(255),
sip_domain_name VARCHAR(255),
monitoring_domain_name VARCHAR(255),
private_network_cidr VARCHAR(8192),
log_level ENUM('info', 'debug') NOT NULL DEFAULT 'info'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Users
CREATE TABLE IF NOT EXISTS users
(
user_sid CHAR(36) NOT NULL UNIQUE,
name VARCHAR(255) NOT NULL,
email VARCHAR(255) NOT NULL,
pending_email VARCHAR(255),
phone VARCHAR(20) UNIQUE,
hashed_password VARCHAR(1024),
account_sid CHAR(36),
service_provider_sid CHAR(36),
force_change BOOLEAN NOT NULL DEFAULT FALSE,
provider VARCHAR(255) NOT NULL,
provider_userid VARCHAR(255),
scope VARCHAR(16) NOT NULL DEFAULT 'read-write',
phone_activation_code VARCHAR(16),
email_activation_code VARCHAR(16),
email_validated BOOLEAN NOT NULL DEFAULT false,
phone_validated BOOLEAN NOT NULL DEFAULT false,
email_content_opt_out BOOLEAN NOT NULL DEFAULT false,
is_active BOOLEAN NOT NULL DEFAULT true,
PRIMARY KEY (user_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- API Keys
CREATE TABLE IF NOT EXISTS api_keys
(
api_key_sid CHAR(36) NOT NULL UNIQUE,
token CHAR(36) NOT NULL UNIQUE,
account_sid CHAR(36),
service_provider_sid CHAR(36),
expires_at TIMESTAMP NULL DEFAULT NULL,
last_used TIMESTAMP NULL DEFAULT NULL,
created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
PRIMARY KEY (api_key_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- SBC Addresses
CREATE TABLE IF NOT EXISTS sbc_addresses
(
sbc_address_sid CHAR(36) NOT NULL UNIQUE,
ipv4 VARCHAR(255) NOT NULL,
port INTEGER NOT NULL DEFAULT 5060,
tls_port INTEGER,
wss_port INTEGER,
service_provider_sid CHAR(36),
last_updated DATETIME,
PRIMARY KEY (sbc_address_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Clients
CREATE TABLE IF NOT EXISTS clients
(
client_sid CHAR(36) NOT NULL UNIQUE,
account_sid CHAR(36) NOT NULL,
is_active BOOLEAN NOT NULL DEFAULT 1,
username VARCHAR(64),
password VARCHAR(1024),
allow_direct_app_calling BOOLEAN NOT NULL DEFAULT 1,
allow_direct_queue_calling BOOLEAN NOT NULL DEFAULT 1,
allow_direct_user_calling BOOLEAN NOT NULL DEFAULT 1,
PRIMARY KEY (client_sid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SET FOREIGN_KEY_CHECKS=1;

-- ============================================
-- Начальные данные
-- ============================================

-- Default service provider
INSERT INTO service_providers (service_provider_sid, name, root_domain) 
VALUES ('3f35518f-5a0d-4c2e-90a5-2407bb3b36f0', 'Default Provider', 'jambonz.local')
ON DUPLICATE KEY UPDATE name=name;

-- Default account
INSERT INTO accounts (account_sid, service_provider_sid, name, webhook_secret) 
VALUES ('ed649e33-e771-403a-8c99-1780eabbc803', '3f35518f-5a0d-4c2e-90a5-2407bb3b36f0', 'Default Account', 'wh-secret-12345')
ON DUPLICATE KEY UPDATE name=name;

-- System information
INSERT INTO system_information (domain_name, sip_domain_name, log_level)
SELECT 'jambonz.local', 'sip.jambonz.local', 'info'
WHERE NOT EXISTS (SELECT 1 FROM system_information);

-- ============================================
-- Готово!
-- ============================================
SELECT 'Jambonz database schema installed successfully!' AS status;

