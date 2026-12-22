Feature: `wp cli` tasks

  Scenario: Ability to set a custom version when building
    Given an empty directory
    And save the {FRAMEWORK_ROOT}/VERSION file as {TRUE_VERSION}
    And a new Phar with version "1.2.3"

    When I run `{PHAR_PATH} cli version`
    Then STDOUT should be:
      """
      WP-CLI 1.2.3
      """
    And the {FRAMEWORK_ROOT}/VERSION file should be:
      """
      {TRUE_VERSION}
      """

  @github-api
  Scenario: Check for updates
    Given an empty directory
    And a new Phar with version "0.0.0"

    When I run `{PHAR_PATH} cli check-update`
    Then STDOUT should contain:
      """
      package_url
      """
    And STDERR should be empty

  @github-api
  Scenario: Do WP-CLI Update
    Given an empty directory
    And a new Phar with version "0.0.0"

    When I run `{PHAR_PATH} --info`
    Then STDOUT should contain:
      """
      WP-CLI version
      """
    And STDOUT should contain:
      """
      0.0.0
      """

    When I run `{PHAR_PATH} cli update --yes`
    Then STDOUT should contain:
      """
      sha512 hash verified:
      """
    And STDOUT should contain:
      """
      Success:
      """
    And STDERR should be empty
    And the return code should be 0

    When I run `{PHAR_PATH} --info`
    Then STDOUT should contain:
      """
      WP-CLI version
      """
    And STDOUT should not contain:
      """
      0.0.0
      """

    When I run `{PHAR_PATH} cli update`
    Then STDOUT should be:
      """
      Success: WP-CLI is at the latest version.
      """

  @github-api
  Scenario: Patch update from 2.8.0 to 2.8.1
    Given an empty directory
    And a new Phar with version "2.8.0"

    When I run `{PHAR_PATH} --version`
    Then STDOUT should be:
      """
      WP-CLI 2.8.0
      """

    When I run `{PHAR_PATH} cli update --patch --yes`
    Then STDOUT should contain:
      """
      sha512 hash verified: c1d40ee90b330ca1f8ddbed14b938b41ec5d9ff723c7c1cf3f41a2d9a1b271079a51a37ea3d1c9aa9c628fdd43449dba3995a8de150a68abbd505b06b91d9d2b
      """
    And STDOUT should contain:
      """
      Success: Updated WP-CLI to 2.8.1
      """
    And STDERR should be empty
    And the return code should be 0

    When I run `{PHAR_PATH} --version`
    Then STDOUT should be:
      """
      WP-CLI 2.8.1
      """

  @github-api
  Scenario: Not a patch update from 2.8.0
    Given an empty directory
    And a new Phar with version "2.8.0"

    When I run `{PHAR_PATH} cli update --no-patch --yes`
    Then STDOUT should contain:
      """
      Success:
      """
    And STDOUT should not contain:
      """
      2.8.1
      """
    And STDERR should be empty
    And the return code should be 0

  Scenario: Install WP-CLI nightly
    Given an empty directory
    And a new Phar with version "2.8.0"

    When I run `{PHAR_PATH} cli update --nightly --yes`
    Then STDOUT should contain:
      """
      sha512 hash verified:
      """
    And STDOUT should contain:
      """
      Success: Updated WP-CLI to the latest nightly release.
      """

    And STDERR should be empty
    And the return code should be 0

  @github-api
  Scenario: Install WP-CLI stable
    Given an empty directory
    And a new Phar with version "2.8.0"
    And a session file:
      """
      y
      """

    When I run `{PHAR_PATH} cli check-update --field=version | head -1`
    Then STDOUT should not be empty
    And save STDOUT as {UPDATE_VERSION}

    When I run `{PHAR_PATH} cli update --stable < session`
    Then STDOUT should contain:
      """
      You are currently using WP-CLI version 2.8.0. Would you like to update to the latest stable release? [y/n]
      """
    And STDOUT should contain:
      """
      sha512 hash verified:
      """
    And STDOUT should contain:
      """
      Success: Updated WP-CLI to the latest stable release.
      """
    And STDERR should be empty
    And the return code should be 0

    When I run `{PHAR_PATH} cli check-update`
    Then STDOUT should be:
      """
      Success: WP-CLI is at the latest version.
      """

    When I run `{PHAR_PATH} cli version`
    Then STDOUT should be:
      """
      WP-CLI {UPDATE_VERSION}
      """

  Scenario: Fail update when sha512 hash cannot be accessed
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli-nightly.phar.sha512 will respond with:
      """
      HTTP/1.1 404 Not Found
      Content-Type: text/plain

      Not Found
      """

    When I try `{PHAR_PATH} cli update --nightly --yes`
    Then STDERR should contain:
      """
      Error: Couldn't access sha512 hash for release (HTTP code 404).
      """
    And the return code should be 1

  Scenario: Fail update when sha512 hash is malformed
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli-nightly.phar.sha512 will respond with:
      """
      HTTP/1.1 200 OK
      Content-Type: text/plain

      invalidsha512hash
      """

    When I try `{PHAR_PATH} cli update --nightly --yes`
    Then STDERR should contain:
      """
      Error: Invalid sha512 hash received for release.
      """
    And the return code should be 1

  Scenario: Fail update when sha512 hash mismatches
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli-nightly.phar.sha512 will respond with:
      """
      HTTP/1.1 200 OK
      Content-Type: text/plain

      deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef
      """

    When I try `{PHAR_PATH} cli update --nightly --yes`
    Then STDERR should contain:
      """
      Error: sha512 hash for download
      """
    And STDERR should contain:
      """
      is different than the release hash (deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef).
      """
    And the return code should be 1

  Scenario: Update only verifies the sha512 hash
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli-nightly.phar.md5 will respond with:
      """
      HTTP/1.1 200 OK
      Content-Type: text/plain

      invalidmd5hash
      """

    When I run `{PHAR_PATH} cli update --nightly --yes`
    Then STDOUT should contain:
      """
      sha512 hash verified:
      """
    And STDOUT should not contain:
      """
      md5
      """
    And STDOUT should contain:
      """
      Success: Updated WP-CLI to the latest nightly release.
      """
    And STDERR should be empty
    And the return code should be 0

  Scenario: Prevent stable update when PHP version requirement is not met
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.manifest.json will respond with:
      """
      HTTP/1.1 200
      Content-Type: application/json

      {
        "requires_php": "99.0.0"
      }
      """

    When I try `{PHAR_PATH} cli update --stable --yes`
    Then STDERR should contain:
      """
      The requested update requires PHP 99.0.0 or higher.
      """
    And the return code should be 1

  Scenario: Prevent nightly update when PHP version requirement is not met
    Given an empty directory
    And a new Phar with version "2.8.0"
    And that HTTP requests to https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli-nightly.manifest.json will respond with:
      """
      HTTP/1.1 200
      Content-Type: application/json

      {
        "requires_php": "99.0.0"
      }
      """

    When I try `{PHAR_PATH} cli update --nightly --yes`
    Then STDERR should contain:
      """
      The requested update requires PHP 99.0.0 or higher.
      """
    And the return code should be 1