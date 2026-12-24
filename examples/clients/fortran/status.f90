! Secure VPN Panel - Fortran offline tools.
!
! Fortran has no HTTP client in its standard library, so instead of a
! fake API client this is a real offline companion to the panel:
!
!   ./status validate <wireguard.conf>
!       Validate a WireGuard config before handing it to wg-quick:
!       [Interface] PrivateKey/Address, [Peer] PublicKey/AllowedIPs,
!       44-char base64 keys, CIDR syntax, Endpoint host:port,
!       numeric ListenPort/PersistentKeepalive, duplicate AllowedIPs,
!       unknown sections/keys. Exit 0 = OK (warnings allowed),
!       1 = errors, 2 = usage/IO error.
!   ./status <wireguard.conf>          (same as validate)
!   ./status build-sub <links.txt> [plain|clash|singbox]
!       Build a /sub/<token> subscription body from share links
!       (one per line). 'plain' (default) is the interoperable
!       base64-of-links body. 'clash'/'singbox' emit a valid config
!       skeleton with the links recorded as comments/metadata:
!       converting share links to native proxy objects is
!       protocol-specific parsing for the panel backend, and this
!       tool does not pretend otherwise.
!   ./status gen-config <private-key> <address-cidr> <peer-public-key>
!                       <endpoint host:port> <allowed-ips> [dns]
!       Print a ready-to-use WireGuard client config (validated
!       first; warnings go to stderr, config to stdout).
!   ./status --help
!
! Build: gfortran -O2 -std=f2018 -o status status.f90

module svp_tools
  implicit none
  private
  public :: validate_file, build_sub, gen_config, print_usage
  public :: is_wg_key, is_cidr, lower

contains

  subroutine print_usage(unit)
    integer, intent(in) :: unit
    write(unit, '(A)') 'Usage:'
    write(unit, '(A)') '  status validate <wireguard.conf>'
    write(unit, '(A)') '  status build-sub <links.txt> [plain|clash|singbox]'
    write(unit, '(A)') '  status gen-config <private-key> <address-cidr>'
    write(unit, '(A)') '         <peer-public-key> <endpoint> <allowed-ips> [dns]'
    write(unit, '(A)') '  status --help'
  end subroutine print_usage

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

  ! WireGuard keys are 32 bytes, base64: 44 chars ending in '='.
  logical function is_wg_key(s)
    character(len=*), intent(in) :: s
    integer :: i, c
    is_wg_key = .false.
    if (len_trim(s) /= 44) return
    if (s(44:44) /= '=') return
    do i = 1, 43
      c = iachar(s(i:i))
      if (.not. ((c >= iachar('A') .and. c <= iachar('Z')) .or. &
                 (c >= iachar('a') .and. c <= iachar('z')) .or. &
                 (c >= iachar('0') .and. c <= iachar('9')) .or. &
                 s(i:i) == '+' .or. s(i:i) == '/')) return
    end do
    is_wg_key = .true.
  end function is_wg_key

  ! IPv4 CIDR check: a.b.c.d/prefix, octets 0-255, prefix 0-32.
  ! IPv6 entries (containing ':') get a light check: prefix 0-128 and
  ! only hex digits, ':' and '.' characters.
  logical function is_cidr(s)
    character(len=*), intent(in) :: s
    integer :: slash, prefix, ios, i, dots, start, octet
    character(len=256) :: addr, part
    is_cidr = .false.
    slash = index(trim(s), '/', back=.true.)
    if (slash <= 1) return
    addr = trim(s(1:slash - 1))
    read(s(slash + 1:), *, iostat=ios) prefix
    if (ios /= 0) return
    if (index(addr, ':') > 0) then
      if (prefix < 0 .or. prefix > 128) return
      do i = 1, len_trim(addr)
        if (index('0123456789abcdefABCDEF:.', addr(i:i)) == 0) return
      end do
      is_cidr = .true.
      return
    end if
    if (prefix < 0 .or. prefix > 32) return
    dots = 0
    start = 1
    do i = 1, len_trim(addr) + 1
      if (i > len_trim(addr) .or. addr(i:i) == '.') then
        if (i == start) return
        part = addr(start:i - 1)
        read(part, *, iostat=ios) octet
        if (ios /= 0 .or. octet < 0 .or. octet > 255) return
        if (i <= len_trim(addr)) dots = dots + 1
        start = i + 1
      end if
    end do
    is_cidr = (dots == 3)
  end function is_cidr

  logical function is_number_in_range(s, lo, hi)
    character(len=*), intent(in) :: s
    integer, intent(in) :: lo, hi
    integer :: n, ios
    read(s, *, iostat=ios) n
    is_number_in_range = (ios == 0 .and. n >= lo .and. n <= hi)
  end function is_number_in_range

  ! Check a comma-separated CIDR list; count problems into `bad`.
  subroutine check_cidr_list(value, label, bad)
    character(len=*), intent(in) :: value, label
    integer, intent(inout) :: bad
    integer :: start, i
    character(len=512) :: entry
    start = 1
    do i = 1, len_trim(value) + 1
      if (i > len_trim(value) .or. value(i:i) == ',') then
        entry = adjustl(value(start:i - 1))
        if (len_trim(entry) > 0 .and. .not. is_cidr(trim(entry))) then
          bad = bad + 1
          write(*, '(A,A,A,A)') 'error: ', label, ' is not a CIDR: ', &
            trim(entry)
        end if
        start = i + 1
      end if
    end do
  end subroutine check_cidr_list

  subroutine validate_file(path, exit_code)
    character(len=*), intent(in) :: path
    integer, intent(out) :: exit_code
    character(len=4096) :: line, section, key, value
    character(len=512) :: seen_allowed(256)
    integer :: unit, ios, eq, close_bracket, npeer, errors, warnings
    integer :: nseen, i
    logical :: seen_interface, has_private, has_address
    logical :: has_public, has_allowed, has_endpoint

    open(newunit=unit, file=trim(path), status='old', action='read', &
         iostat=ios)
    if (ios /= 0) then
      write(0, '(A,A)') 'error: cannot open ', trim(path)
      exit_code = 2
      return
    end if

    section = ''
    npeer = 0
    errors = 0
    warnings = 0
    nseen = 0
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
          write(*, '(A,A,A)') 'warning: unknown section [', &
            trim(section), ']'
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
          if (.not. is_wg_key(trim(value))) then
            warnings = warnings + 1
            write(*, '(A)') &
              'warning: PrivateKey is not a 44-char base64 key'
          end if
        case ('address')
          has_address = .true.
          call check_cidr_list(trim(value), 'Address', errors)
        case ('listenport')
          if (.not. is_number_in_range(trim(value), 1, 65535)) then
            errors = errors + 1
            write(*, '(A,A)') 'error: ListenPort out of range: ', &
              trim(value)
          end if
        case ('dns', 'mtu', 'table', 'preup', 'postup', 'predown', &
              'postdown', 'saveconfig', 'fwmark')
          ! Known optional [Interface] keys.
        case default
          warnings = warnings + 1
          write(*, '(A,A)') 'warning: unknown [Interface] key: ', trim(key)
        end select
      case ('peer')
        select case (trim(key))
        case ('publickey')
          has_public = .true.
          if (.not. is_wg_key(trim(value))) then
            warnings = warnings + 1
            write(*, '(A)') &
              'warning: PublicKey is not a 44-char base64 key'
          end if
        case ('presharedkey')
          if (.not. is_wg_key(trim(value))) then
            warnings = warnings + 1
            write(*, '(A)') &
              'warning: PresharedKey is not a 44-char base64 key'
          end if
        case ('allowedips')
          has_allowed = .true.
          call check_cidr_list(trim(value), 'AllowedIPs', errors)
          do i = 1, nseen
            if (trim(seen_allowed(i)) == trim(value)) then
              warnings = warnings + 1
              write(*, '(A,A)') 'warning: duplicate AllowedIPs: ', &
                trim(value)
            end if
          end do
          if (nseen < size(seen_allowed)) then
            nseen = nseen + 1
            seen_allowed(nseen) = trim(value)
          end if
        case ('endpoint')
          has_endpoint = .true.
          if (index(value, ':', back=.true.) == 0) then
            errors = errors + 1
            write(*, '(A,A)') 'error: Endpoint must be host:port: ', &
              trim(value)
          end if
        case ('persistentkeepalive')
          if (.not. is_number_in_range(trim(value), 0, 65535)) then
            errors = errors + 1
            write(*, '(A,A)') &
              'error: PersistentKeepalive out of range: ', trim(value)
          end if
        case default
          warnings = warnings + 1
          write(*, '(A,A)') 'warning: unknown [Peer] key: ', trim(key)
        end select
      case default
        errors = errors + 1
        write(*, '(A,A)') 'error: key outside [Interface]/[Peer]: ', &
          trim(key)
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
      exit_code = 1
    else
      write(*, '(A)') 'OK'
      exit_code = 0
    end if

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
        write(*, '(A)') &
          'warning: [Peer] has no Endpoint (server-side peer?)'
      end if
    end subroutine check_peer

  end subroutine validate_file

  ! Standard base64 encoding of a string.
  function base64_encode(input) result(output)
    character(len=*), intent(in) :: input
    character(len=:), allocatable :: output
    character(len=64), parameter :: alphabet = &
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    integer :: i, n, b1, b2, b3, out_len, pos
    n = len(input)
    out_len = 4 * ((n + 2) / 3)
    allocate(character(len=out_len) :: output)
    pos = 1
    do i = 1, n, 3
      b1 = iachar(input(i:i))
      if (i + 1 <= n) then
        b2 = iachar(input(i + 1:i + 1))
      else
        b2 = 0
      end if
      if (i + 2 <= n) then
        b3 = iachar(input(i + 2:i + 2))
      else
        b3 = 0
      end if
      output(pos:pos) = alphabet(b1 / 4 + 1:b1 / 4 + 1)
      output(pos + 1:pos + 1) = &
        alphabet(mod(b1, 4) * 16 + b2 / 16 + 1: &
                 mod(b1, 4) * 16 + b2 / 16 + 1)
      if (i + 1 <= n) then
        output(pos + 2:pos + 2) = &
          alphabet(mod(b2, 16) * 4 + b3 / 64 + 1: &
                   mod(b2, 16) * 4 + b3 / 64 + 1)
      else
        output(pos + 2:pos + 2) = '='
      end if
      if (i + 2 <= n) then
        output(pos + 3:pos + 3) = &
          alphabet(mod(b3, 64) + 1:mod(b3, 64) + 1)
      else
        output(pos + 3:pos + 3) = '='
      end if
      pos = pos + 4
    end do
  end function base64_encode

  subroutine build_sub(path, fmt, exit_code)
    character(len=*), intent(in) :: path, fmt
    integer, intent(out) :: exit_code
    character(len=4096) :: line
    character(len=4096) :: links(512)
    character(len=:), allocatable :: joined
    integer :: unit, ios, nlinks, i

    if (trim(fmt) /= 'plain' .and. trim(fmt) /= 'clash' .and. &
        trim(fmt) /= 'singbox') then
      write(0, '(A)') 'error: format must be plain, clash or singbox'
      exit_code = 2
      return
    end if
    open(newunit=unit, file=trim(path), status='old', action='read', &
         iostat=ios)
    if (ios /= 0) then
      write(0, '(A,A)') 'error: cannot open ', trim(path)
      exit_code = 2
      return
    end if
    nlinks = 0
    do
      read(unit, '(A)', iostat=ios) line
      if (ios /= 0) exit
      line = adjustl(line)
      if (len_trim(line) == 0) cycle
      if (line(1:1) == '#') cycle
      if (nlinks >= size(links)) then
        write(0, '(A)') 'error: too many links (max 512)'
        close(unit)
        exit_code = 1
        return
      end if
      nlinks = nlinks + 1
      links(nlinks) = trim(line)
    end do
    close(unit)
    if (nlinks == 0) then
      write(0, '(A)') 'error: no share links found'
      exit_code = 1
      return
    end if

    select case (trim(fmt))
    case ('plain')
      joined = ''
      do i = 1, nlinks
        joined = joined // trim(links(i)) // char(10)
      end do
      write(*, '(A)') base64_encode(joined)
    case ('clash')
      write(*, '(A)') '# Secure VPN Panel subscription (Clash)'
      write(*, '(A)') '# Share links are comments; convert each into a'
      write(*, '(A)') '# proxies: entry with your panel backend first.'
      write(*, '(A)') 'mixed-port: 7890'
      write(*, '(A)') 'allow-lan: false'
      write(*, '(A)') 'mode: rule'
      write(*, '(A)') 'log-level: info'
      write(*, '(A)') 'proxies: []'
      write(*, '(A)') 'proxy-groups:'
      write(*, '(A)') '  - name: PROXY'
      write(*, '(A)') '    type: select'
      write(*, '(A)') '    proxies: [DIRECT]'
      write(*, '(A)') 'rules:'
      write(*, '(A)') '  - MATCH,PROXY'
      do i = 1, nlinks
        write(*, '(A,A)') '# link: ', trim(links(i))
      end do
    case ('singbox')
      write(*, '(A)') '{'
      write(*, '(A)') '  "log": {"level": "info"},'
      write(*, '(A)') '  "outbounds": ['
      write(*, '(A)') '    {"type": "direct", "tag": "direct"}'
      write(*, '(A)') '  ],'
      write(*, '(A)') '  "route": {"final": "direct"}'
      write(*, '(A)') '}'
      write(*, '(A)') '% share links (strip before serving):'
      do i = 1, nlinks
        write(*, '(A)') trim(links(i))
      end do
    end select
    exit_code = 0
  end subroutine build_sub

  subroutine gen_config(private_key, address, public_key, endpoint, &
                        allowed_ips, dns, exit_code)
    character(len=*), intent(in) :: private_key, address, public_key
    character(len=*), intent(in) :: endpoint, allowed_ips, dns
    integer, intent(out) :: exit_code
    integer :: bad
    bad = 0
    if (.not. is_wg_key(trim(private_key))) then
      write(0, '(A)') 'warning: private key is not a 44-char base64 key'
    end if
    if (.not. is_wg_key(trim(public_key))) then
      write(0, '(A)') 'warning: public key is not a 44-char base64 key'
    end if
    if (.not. is_cidr(trim(address))) then
      write(0, '(A,A)') 'error: address is not a CIDR: ', trim(address)
      bad = bad + 1
    end if
    call check_cidr_list(trim(allowed_ips), 'AllowedIPs', bad)
    if (index(endpoint, ':', back=.true.) == 0) then
      write(0, '(A,A)') 'error: endpoint must be host:port: ', &
        trim(endpoint)
      bad = bad + 1
    end if
    if (bad > 0) then
      exit_code = 1
      return
    end if
    write(*, '(A)') '[Interface]'
    write(*, '(A,A)') 'PrivateKey = ', trim(private_key)
    write(*, '(A,A)') 'Address = ', trim(address)
    if (len_trim(dns) > 0) write(*, '(A,A)') 'DNS = ', trim(dns)
    write(*, '(A)') ''
    write(*, '(A)') '[Peer]'
    write(*, '(A,A)') 'PublicKey = ', trim(public_key)
    write(*, '(A,A)') 'Endpoint = ', trim(endpoint)
    write(*, '(A,A)') 'AllowedIPs = ', trim(allowed_ips)
    write(*, '(A)') 'PersistentKeepalive = 25'
    exit_code = 0
  end subroutine gen_config

end module svp_tools

program svp_status
  use svp_tools
  implicit none
  character(len=4096) :: arg1, arg2, arg3, arg4, arg5, arg6, arg7
  integer :: nargs, exit_code

  nargs = command_argument_count()
  if (nargs < 1) then
    call print_usage(0)
    call exit(2)
  end if
  call get_command_argument(1, arg1)
  select case (trim(arg1))
  case ('-h', '--help', 'help')
    call print_usage(6)
    call exit(0)
  case ('validate')
    if (nargs /= 2) then
      call print_usage(0)
      call exit(2)
    end if
    call get_command_argument(2, arg2)
    call validate_file(trim(arg2), exit_code)
    call exit(exit_code)
  case ('build-sub')
    if (nargs < 2 .or. nargs > 3) then
      call print_usage(0)
      call exit(2)
    end if
    call get_command_argument(2, arg2)
    arg3 = 'plain'
    if (nargs == 3) call get_command_argument(3, arg3)
    call build_sub(trim(arg2), trim(arg3), exit_code)
    call exit(exit_code)
  case ('gen-config')
    if (nargs < 6 .or. nargs > 7) then
      call print_usage(0)
      call exit(2)
    end if
    call get_command_argument(2, arg2)
    call get_command_argument(3, arg3)
    call get_command_argument(4, arg4)
    call get_command_argument(5, arg5)
    call get_command_argument(6, arg6)
    arg7 = ''
    if (nargs == 7) call get_command_argument(7, arg7)
    call gen_config(trim(arg2), trim(arg3), trim(arg4), trim(arg5), &
                    trim(arg6), trim(arg7), exit_code)
    call exit(exit_code)
  case default
    ! Bare filename: validate it (backwards compatible).
    if (nargs /= 1) then
      call print_usage(0)
      call exit(2)
    end if
    call validate_file(trim(arg1), exit_code)
    call exit(exit_code)
  end select
end program svp_status
