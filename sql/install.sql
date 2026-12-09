-- Kuro Tickets Database Schema (MariaDB / MySQL + oxmysql)
-- Run this SQL file before starting the resource.

CREATE TABLE IF NOT EXISTS `kuro_tickets` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `reporter_identifier` VARCHAR(64) NOT NULL,
    `reporter_name` VARCHAR(100) NOT NULL,
    `category` VARCHAR(32) NOT NULL DEFAULT 'bug',
    `title` VARCHAR(100) NOT NULL,
    `description` TEXT NOT NULL,
    `coords_x` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `coords_y` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `coords_z` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `status` ENUM('open', 'in_progress', 'resolved') NOT NULL DEFAULT 'open',
    `assigned_to` VARCHAR(100) DEFAULT NULL,
    `resolution_note` VARCHAR(500) DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_status_created` (`status`, `created_at` DESC),
    INDEX `idx_reporter` (`reporter_identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
