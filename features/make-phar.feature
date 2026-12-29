Feature: Check `utils/make-phar.php` output

  Scenario: Check autoload stripping of phpcs development classes
    Given an empty directory
    And a new Phar with the same version
    And a custom-cmd.php file:
      """
      <?php

      WP_CLI::add_command( 'command example', 'PHPCSStandards\Composer\Plugin\Installers\PHPCodeSniffer\Plugin' );
      """

    When I try `php -derror_log='' {PHAR_PATH} --require=custom-cmd.php help`
    Then the return code should be 1
    And STDERR should contain:
      """
      Error: Callable
      """
    And STDERR should not contain:
      """
      PHP Warning
      """
    And STDOUT should be empty

    When I run `php -r 'echo preg_match_all( "#/dealerdirect|[^/]/squizlabs(?!/PHP_CodeSniffer/wiki)|/wimg#", (string) file_get_contents( "{PHAR_PATH}" ) );'`
    Then STDOUT should be:
      """
      0
      """
    And STDERR should be empty

    When I run `php -r '$d = require "phar://{PHAR_PATH}/vendor/composer/installed.php"; $v = $d["versions"]; echo ( false === $d["root"]["dev"] && empty( array_intersect( [ "dealerdirect/phpcodesniffer-composer-installer", "squizlabs/php_codesniffer", "wimg/php-compatibility", "phpunit/phpunit" ], array_keys( $v ) ) ) && isset( $v["wp-cli/wp-cli"]["install_path"], $v["wp-cli/package-command"]["install_path"] ) && is_dir( $v["wp-cli/wp-cli"]["install_path"] ) && is_dir( $v["wp-cli/package-command"]["install_path"] ) ) ? "ok" : "fail";'`
    Then STDOUT should be:
      """
      ok
      """
    And STDERR should be empty

  Scenario: Phar renaming affects template path resolution
    Given an empty directory
    And a new Phar with the same version
    And a WP installation
    And I run `wp plugin install https://github.com/wp-cli-test/generic-example-plugin/releases/download/v0.1.1/generic-example-plugin.0.1.1.zip --activate`
    And I run `wp plugin deactivate generic-example-plugin`

    When I run `php {PHAR_PATH} plugin get generic-example-plugin --fields=title,status,version,author,description --format=csv`
    Then STDOUT should contain:
      """
      title,"Example Plugin"
      status,inactive
      version,0.1.0
      author,"YOUR NAME HERE"
      description,"PLUGIN DESCRIPTION HERE"
      """
    And STDERR should be empty

    When I run `cp {PHAR_PATH} wp`
    And I try `php wp plugin get generic-example-plugin`
    Then STDERR should not contain:
      """
      Error: Couldn't find plugin-status.mustache
      """
    And the return code should be 0

  Scenario: Phar is signed with SHA-512
    Given an empty directory
    And a new Phar with the same version

    When I run `cp "{PHAR_PATH}" signed.phar`
    And I run `php -r "echo (new Phar( 'signed.phar' ))->getSignature()['hash_type'];"`
    Then STDOUT should be:
      """
      SHA-512
      """

  Scenario: Bundled command assets are included in the Phar
    Given an empty directory
    And a new Phar with the same version
    And a check-phar.php file:
      """
      <?php
      $phar = new Phar( $_SERVER['argv'][1] );
      echo isset( $phar['vendor/wp-cli/i18n-command/assets/block-i18n.json'] ) && isset( $phar['vendor/wp-cli/i18n-command/assets/theme-i18n.json'] ) ? 'present' : 'missing';
      """

    When I run `php check-phar.php "{PHAR_PATH}"`
    Then STDOUT should be:
      """
      present
      """

  Scenario: Dev-only Symfony packages are excluded from the Phar
    Given an empty directory
    And a new Phar with the same version
    And a check-phar.php file:
      """
      <?php
      $phar  = new Phar( $_SERVER['argv'][1] );
      $found = 0;
      foreach ( new RecursiveIteratorIterator( $phar ) as $file ) {
          if ( false !== strpos( str_replace( '\\', '/', $file->getPathname() ), '/vendor/symfony/' ) ) {
              ++$found;
          }
      }
      echo $found;
      """

    When I run `php check-phar.php "{PHAR_PATH}"`
    Then STDOUT should be:
      """
      0
      """

  Scenario: Minimal CLI Phar built with --build=cli runs CLI commands
    Given an empty directory

    When I run `php -dphar.readonly=0 "{PROJECT_DIR}/utils/make-phar.php" wp-cli-cli.phar --build=cli --quiet`
    Then the wp-cli-cli.phar file should exist

    When I run `php wp-cli-cli.phar cli version`
    Then STDOUT should contain:
      """
      WP-CLI
      """
    And STDERR should be empty

    When I try `php wp-cli-cli.phar plugin list`
    Then the return code should be 1
    And STDERR should contain:
      """
      'plugin' is not a registered wp command.
      """
