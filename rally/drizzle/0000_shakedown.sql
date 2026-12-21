CREATE TABLE `drivers` (
	`rally` text NOT NULL,
	`driver` text NOT NULL,
	`revision` integer NOT NULL,
	`entry` text NOT NULL,
	PRIMARY KEY(`rally`, `driver`)
);
