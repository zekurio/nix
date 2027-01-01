# Start Pi in a checkout under ~/Git on a remote host.
def pi-ssh [host: string, project: string, --continue (-c)] {
  if $host not-in [adam lilith] {
    error make {msg: 'Choose adam or lilith'}
  }
  # SSH passes the command to the remote login shell as a single string.
  if $project !~ '^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$' {
    error make {msg: 'Expected a checkout name under ~/Git'}
  }
  let cmd = if $continue { 'pi -c' } else { 'pi' }
  ^ssh -t $host $'cd ~/Git/($project) && exec ($cmd)'
}
