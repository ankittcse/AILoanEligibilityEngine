# Apply locally on Ubuntu 24.04 after cloud-init completes.
package { ['docker.io', 'docker-compose-v2', 'apache2', 'apache2-utils', 'nagios4', 'monitoring-plugins']:
  ensure => installed,
}

service { 'docker':
  ensure  => running,
  enable  => true,
  require => [Package['docker.io'], Package['docker-compose-v2']],
}

service { 'apache2':
  ensure  => running,
  enable  => true,
  require => [Package['apache2'], Package['nagios4']],
}

service { 'nagios4':
  ensure  => running,
  enable  => true,
  require => [Package['nagios4'], Package['monitoring-plugins']],
}

file { '/opt/homeloan':
  ensure => directory,
  owner  => 'root',
  group  => 'root',
  mode   => '0750',
}
