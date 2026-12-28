Feature: Check `utils/make-phar.php` output

  @broken
  # TODO: Composer v2 has added a new install-path which references dealerdirect:
  # 'install_path' => __DIR__ . '/../dealerdirect/phpcodesniffer-composer-installer',
  Scenario: Check autoload stripping of phpcs development classes
    Given an empty directory
    And a new Phar with the same version
    And a custom-cmd.php file:
      """
      <?php

      WP_CLI::add_command( 'command example', 'Dealerdirect\Composer\Plugin\Installers\PHPCodeSniffer\Plugin' );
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

    When I try `grep -a '/dealerdirect\|[^/]/squizlabs(?!/PHP_CodeSniffer/wiki)\|/wimg' {PHAR_PATH}`
    Then the return code should be 1
    And STDOUT should be empty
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

  Scenario: Phar stub embeds opt-in worker fast path when Worker\Protocol is present and preserves normal cold execution
    Given an empty directory
    And a new Phar with the same version

    When I run `php -d memory_limit=777M {PHAR_PATH} eval 'echo ini_get( "memory_limit" );' --skip-wordpress`
    Then STDOUT should be:
      """
      777M
      """

    When I run `WP_CLI_ENABLE_WORKER=1 php -d memory_limit=512M {PHAR_PATH} eval 'echo ini_get( "memory_limit" );' --skip-wordpress`
    Then STDOUT should be:
      """
      512M
      """

    When I run `php -r '$phar = new Phar( "{PHAR_PATH}" ); $stub = $phar->getStub(); $has_proto = isset( $phar["vendor/wp-cli/wp-cli/php/WP_CLI/Worker/Protocol.php"] ); $has_stub = false !== strpos( $stub, "WP_CLI_ENABLE_WORKER" ); echo ( $has_proto === $has_stub ) ? "matched" : "mismatch";'`
    Then STDOUT should be:
      """
      matched
      """
