CREATE TABLE "profiles" (
	"user_id" text PRIMARY KEY,
	"pseudo" text NOT NULL,
	"age" integer NOT NULL,
	"city" text NOT NULL,
	"bio" text DEFAULT '' NOT NULL,
	"interests" text[] DEFAULT '{}'::text[] NOT NULL,
	"photo_version" text,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE UNIQUE INDEX "profiles_pseudo_lower_idx" ON "profiles" (lower("pseudo"));
--> statement-breakpoint
