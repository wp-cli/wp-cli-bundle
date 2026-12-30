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

    Given a check-installed.php file:
      """
      <?php
      $installed = require 'phar://' . $_SERVER['argv'][1] . '/vendor/composer/installed.php';

      // Composer also lists names that an installed package merely replaces. Those have no install path.
      $packages = array_filter(
          $installed['versions'],
          static function ( $package ) {
              return isset( $package['install_path'] );
          }
      );

      $development = [ 'dealerdirect/phpcodesniffer-composer-installer', 'squizlabs/php_codesniffer', 'wimg/php-compatibility', 'phpunit/phpunit' ];

      echo json_encode(
          [
              'dev'         => $installed['root']['dev'],
              'development' => array_values( array_intersect( $development, array_keys( $packages ) ) ),
              'framework'   => isset( $packages['wp-cli/wp-cli'] ) && is_dir( $packages['wp-cli/wp-cli']['install_path'] ),
              'command'     => isset( $packages['wp-cli/package-command'] ) && is_dir( $packages['wp-cli/package-command']['install_path'] ),
          ]
      );
      """

    When I run `php check-installed.php "{PHAR_PATH}"`
    Then STDOUT should be:
      """
      {"dev":false,"development":[],"framework":true,"command":true}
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
    And a find-make-phar.php file:
      """
      <?php
      // The bundle is either the project itself or one of its dependencies.
      $path = $_SERVER['argv'][1] . '/vendor/wp-cli/wp-cli-bundle/utils/make-phar.php';
      if ( ! file_exists( $path ) ) {
          $path = $_SERVER['argv'][1] . '/utils/make-phar.php';
      }
      echo $path;
      """

    When I run `php find-make-phar.php "{PROJECT_DIR}"`
    Then save STDOUT as {MAKE_PHAR_PATH}

    When I run `php -dphar.readonly=0 "{MAKE_PHAR_PATH}" wp-cli-cli.phar --build=cli --quiet`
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
