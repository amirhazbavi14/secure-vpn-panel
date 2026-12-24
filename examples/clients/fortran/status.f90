! Secure VPN Panel - Fortran example: WireGuard config validator.
!
! Fortran has no HTTP client in its standard library, so instead of a
! fake API client this is a real offline tool: it validates a
! WireGuard .conf file (the kind the panel generates) before you hand
! it to wg-quick.
!
! Checks:
!   [Interface] present, with PrivateKey and Address
!   at least one [Peer], each with PublicKey and AllowedIPs
!   keys are 44-char base64 (warning otherwise)
!   Address / AllowedIPs carry a /prefix (warning otherwise)
!   Endpoint present per peer (warning - server-side peers omit it)
!   unknown sections and malformed lines are reported
!
! Usage:  ./status <wireguard.conf>
! Exit:   0 = OK (warnings allowed), 1 = errors found, 2 = usage/IO.

program wg_config_check
  implicit none

  character(len=4096) :: path, line, section, key, value
  integer :: unit, ios, eq, close_bracket, npeer, errors, warnings
  logical :: seen_interface, has_private, has_address
  logical :: has_public, has_allowed, has_endpoint

  if (command_argument_count() < 1) then
    write(0, '(A)') 'usage: status <wireguard.conf>'
    call exit(2)
  end if
  call get_command_argument(1, path)

  open(newunit=unit, file=trim(path), status='old', action='read', iostat=ios)
  if (ios /= 0) then
    write(0, '(A,A)') 'error: cannot open ', trim(path)
    call exit(2)
  end if

  section = ''
  npeer = 0
  errors = 0
  warnings = 0
  seen_interface = .false.
  has_private = .false.
  has_address = .false.
  has_public = .false.
  has_allowed = .false.
  has_endpoint = .false.

  do
    read(unit, '(A)', iostat=ios) line
    if (ios /= 0) exit
    line = adjustl(line)
    if (len_trim(line) == 0) cycle
    if (line(1:1) == '#' .or. line(1:1) == ';') cycle

    if (line(1:1) == '[') then
      close_bracket = index(line, ']')
      if (close_bracket <= 2) then
        errors = errors + 1
        write(*, '(A,A)') 'error: malformed section header: ', trim(line)
        cycle
      end if
      if (trim(section) == 'peer') call check_peer()
      section = lower(trim(line(2:close_bracket - 1)))
      select case (trim(section))
      case ('interface')
        if (seen_interface) then
          warnings = warnings + 1
          write(*, '(A)') 'warning: duplicate [Interface] section'
        end if
        seen_interface = .true.
      case ('peer')
        npeer = npeer + 1
        has_public = .false.
        has_allowed = .false.
        has_endpoint = .false.
      case default
        warnings = warnings + 1
        write(*, '(A,A,A)') 'warning: unknown section [', trim(section), ']'
      end select
      cycle
    end if

    eq = index(line, '=')
    if (eq == 0) then
      errors = errors + 1
      write(*, '(A,A)') 'error: expected "key = value": ', trim(line)
      cycle
    end if
    key = lower(trim(adjustl(line(1:eq - 1))))
    value = trim(adjustl(line(eq + 1:)))
    if (len_trim(value) == 0) then
      errors = errors + 1
      write(*, '(A,A)') 'error: empty value for key ', trim(key)
      cycle
    end if

    select case (trim(section))
    case ('interface')
      select case (trim(key))
      case ('privatekey')
        has_private = .true.
        call check_key('PrivateKey', value)
      case ('address')
        has_address = .true.
        if (index(value, '/') == 0) then
          warnings = warnings + 1
          write(*, '(A)') 'warning: Address has no /prefix'
        end if
      case ('dns', 'listenport', 'mtu', 'table', 'preup', 'postup', &
            'predown', 'postdown', 'saveconfig', 'fwmark')
        ! Known optional [Interface] keys.
      case default
        warnings = warnings + 1
        write(*, '(A,A)') 'warning: unknown [Interface] key: ', trim(key)
      end select
    case ('peer')
      select case (trim(key))
      case ('publickey')
        has_public = .true.
        call check_key('PublicKey', value)
      case ('allowedips')
        has_allowed = .true.
        if (index(value, '/') == 0) then
          warnings = warnings + 1
          write(*, '(A)') 'warning: AllowedIPs has no /prefix'
        end if
      case ('endpoint')
        has_endpoint = .true.
      case ('presharedkey')
        call check_key('PresharedKey', value)
      case ('persistentkeepalive')
        ! Known optional [Peer] key.
      case default
        warnings = warnings + 1
        write(*, '(A,A)') 'warning: unknown [Peer] key: ', trim(key)
      end select
    case default
      errors = errors + 1
      write(*, '(A,A)') 'error: key outside [Interface]/[Peer]: ', trim(key)
    end select
  end do
  close(unit)

  if (trim(section) == 'peer') call check_peer()

  if (.not. seen_interface) then
    errors = errors + 1
    write(*, '(A)') 'error: missing [Interface] section'
  else
    if (.not. has_private) then
      errors = errors + 1
      write(*, '(A)') 'error: [Interface] has no PrivateKey'
    end if
    if (.not. has_address) then
      errors = errors + 1
      write(*, '(A)') 'error: [Interface] has no Address'
    end if
  end if
  if (npeer == 0) then
    errors = errors + 1
    write(*, '(A)') 'error: no [Peer] section'
  end if

  write(*, '(A,I0,A,I0,A,I0,A)') 'checked ', npeer, ' peer(s): ', &
    errors, ' error(s), ', warnings, ' warning(s)'
  if (errors > 0) then
    write(*, '(A)') 'INVALID'
    call exit(1)
  end if
  write(*, '(A)') 'OK'

contains

  subroutine check_peer()
    if (.not. has_public) then
      errors = errors + 1
      write(*, '(A)') 'error: [Peer] has no PublicKey'
    end if
    if (.not. has_allowed) then
      errors = errors + 1
      write(*, '(A)') 'error: [Peer] has no AllowedIPs'
    end if
    if (.not. has_endpoint) then
      warnings = warnings + 1
      write(*, '(A)') 'warning: [Peer] has no Endpoint (normal for server-side peers)'
    end if
  end subroutine check_peer

  subroutine check_key(name, val)
    character(len=*), intent(in) :: name, val
    ! WireGuard keys are 32 bytes, base64-encoded: 44 chars ending in '='.
    if (len_trim(val) /= 44 .or. val(44:44) /= '=') then
      warnings = warnings + 1
      write(*, '(A,A,A)') 'warning: ', name, &
        ' is not a 44-character base64 key (placeholder?)'
    end if
  end subroutine check_key

  function lower(s) result(r)
    character(len=*), intent(in) :: s
    character(len=len(s)) :: r
    integer :: i, c
    do i = 1, len(s)
      c = iachar(s(i:i))
      if (c >= iachar('A') .and. c <= iachar('Z')) then
        r(i:i) = achar(c + 32)
      else
        r(i:i) = s(i:i)
      end if
    end do
  end function lower

end program wg_config_check
