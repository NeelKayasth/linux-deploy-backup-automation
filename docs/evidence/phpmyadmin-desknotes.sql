-- phpMyAdmin SQL Dump
-- version 5.2.2
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1:3306
-- Generation Time: Nov 21, 2026 at 01:11 PM
-- Server version: 10.11.14-MariaDB-0ubuntu0.24.04.1
-- PHP Version: 8.3.6

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `desknotes`
--

-- --------------------------------------------------------

--
-- Table structure for table `notes`
--

CREATE TABLE `notes` (
  `id` int(10) UNSIGNED NOT NULL,
  `title` varchar(120) NOT NULL,
  `body` text NOT NULL,
  `status` enum('open','done') NOT NULL DEFAULT 'open',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `notes`
--

INSERT INTO `notes` (`id`, `title`, `body`, `status`, `created_at`, `updated_at`) VALUES
(1, 'Renew the intranet TLS certificate', 'The office intranet certificate expires on Friday. Open a request with the hosting panel and paste the new chain into the Apache vhost.', 'open', '2026-11-21 12:56:21', '2026-11-21 12:56:21'),
(2, 'Reception printer jam on tray 2', 'The printer on the front desk jams when someone prints double-sided. The tray 2 rollers look worn. A replacement roller is on order.', 'done', '2026-11-21 12:56:21', '2026-11-21 12:57:17'),
(3, 'Holiday banner still says last year', 'The banner on the staff home page still mentions the 2025 shutdown dates. Swap in the 2026 dates.', 'done', '2026-11-21 12:56:21', '2026-11-21 12:56:21'),
(4, 'Lobby plant needs water', 'The ficus by reception is dry. Water it before the Monday standup.', 'open', '2026-11-21 12:57:17', '2026-11-21 12:57:17');

--
-- Indexes for dumped tables
--

--
-- Indexes for table `notes`
--
ALTER TABLE `notes`
  ADD PRIMARY KEY (`id`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `notes`
--
ALTER TABLE `notes`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
