// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title ServerRegistry
/// @notice On-chain registry for secure-vpn-panel: servers, users and
/// subscription token hashes.
///
/// Honest scope note: a smart contract cannot run a VPN. It cannot open
/// sockets, tunnel traffic, or hold a WireGuard session. What it CAN do
/// is act as a public, tamper-evident directory: admins publish which
/// servers exist, which user addresses hold subscriptions, and the
/// HASHES of subscription tokens, so any client (or the agent itself)
/// can verify "is this subscription still valid?" against the chain
/// instead of trusting one web page.
///
/// Never store agent tokens, private keys, passwords, or plaintext
/// subscription tokens here - every value in a contract is public
/// forever. Subscription tokens are stored only as
/// keccak256(abi.encodePacked(token)) hashes; presenting the token to
/// `isSubscriptionValid` hashes it in the call, so use a read-only
/// eth_call (never a transaction) or the token becomes public too.
///
/// Access control: the deployer is `owner`. The owner manages admins;
/// owner + admins manage servers/users/subscriptions. Ownership
/// transfer is two-step (propose + accept) so a typo cannot brick it.
contract ServerRegistry {
    address public owner;
    address public pendingOwner;
    mapping(address => bool) public admins;

    // ------------------------------------------------------------------
    // Servers
    // ------------------------------------------------------------------
    struct Server {
        string name; // e.g. "Frankfurt 1"
        string endpoint; // host name or IP, e.g. "vpn.example.com"
        uint16 port; // agent/API or WireGuard port, e.g. 8787 / 51820
        bool active;
        uint256 addedAt; // block timestamp when registered
    }

    mapping(bytes32 => Server) private _servers;
    mapping(bytes32 => uint256) private _serverIndexPlusOne; // 0 = absent
    bytes32[] private _serverIds;

    // ------------------------------------------------------------------
    // Users (keyed by wallet address; profile data stays off-chain,
    // only an optional hash of it is anchored here)
    // ------------------------------------------------------------------
    struct User {
        bytes32 profileHash; // keccak256 of off-chain profile, or 0
        bool active;
        uint256 addedAt;
    }

    mapping(address => User) private _users;
    mapping(address => uint256) private _userIndexPlusOne; // 0 = absent
    address[] private _userAddrs;

    // ------------------------------------------------------------------
    // Subscriptions, keyed by keccak256(token). The token itself is
    // the secret in GET /sub/<token>; only its hash lives on-chain.
    // ------------------------------------------------------------------
    struct Subscription {
        address user;
        bytes32 serverId; // bytes32(0) = any server
        uint64 expiresAt; // unix seconds; 0 = no expiry
        uint256 quotaBytes; // 0 = unlimited
        bool revoked;
        uint256 addedAt;
    }

    mapping(bytes32 => Subscription) private _subscriptions;
    bytes32[] private _subscriptionHashes;

    // ------------------------------------------------------------------
    // Events
    // ------------------------------------------------------------------
    event OwnershipTransferStarted(address indexed previousOwner, address indexed newOwner);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event AdminChanged(address indexed admin, bool enabled);
    event ServerAdded(bytes32 indexed id, string name, string endpoint, uint16 port);
    event ServerUpdated(bytes32 indexed id, string name, string endpoint, uint16 port);
    event ServerRemoved(bytes32 indexed id);
    event ServerActiveChanged(bytes32 indexed id, bool active);
    event UserAdded(address indexed user, bytes32 profileHash);
    event UserActiveChanged(address indexed user, bool active);
    event UserProfileChanged(address indexed user, bytes32 profileHash);
    event SubscriptionAdded(
        bytes32 indexed tokenHash, address indexed user, bytes32 indexed serverId,
        uint64 expiresAt, uint256 quotaBytes
    );
    event SubscriptionRevoked(bytes32 indexed tokenHash);
    event SubscriptionExtended(bytes32 indexed tokenHash, uint64 expiresAt, uint256 quotaBytes);

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    modifier onlyAdmin() {
        require(msg.sender == owner || admins[msg.sender], "not admin");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    // ------------------------------------------------------------------
    // Ownership & admins
    // ------------------------------------------------------------------
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "zero address");
        pendingOwner = newOwner;
        emit OwnershipTransferStarted(owner, newOwner);
    }

    function acceptOwnership() external {
        require(msg.sender == pendingOwner, "not pending owner");
        emit OwnershipTransferred(owner, pendingOwner);
        owner = pendingOwner;
        pendingOwner = address(0);
    }

    function setAdmin(address admin, bool enabled) external onlyOwner {
        require(admin != address(0), "zero address");
        admins[admin] = enabled;
        emit AdminChanged(admin, enabled);
    }

    // ------------------------------------------------------------------
    // Servers
    // ------------------------------------------------------------------
    /// @notice Register a server. `id` is any unique key, e.g.
    /// keccak256("frankfurt-1").
    function addServer(
        bytes32 id,
        string calldata name,
        string calldata endpoint,
        uint16 port
    ) external onlyAdmin {
        require(id != bytes32(0), "zero id");
        require(_serverIndexPlusOne[id] == 0, "already registered");
        require(bytes(endpoint).length > 0, "empty endpoint");
        require(port != 0, "zero port");
        _servers[id] = Server({
            name: name,
            endpoint: endpoint,
            port: port,
            active: true,
            addedAt: block.timestamp
        });
        _serverIds.push(id);
        _serverIndexPlusOne[id] = _serverIds.length;
        emit ServerAdded(id, name, endpoint, port);
    }

    function updateServer(
        bytes32 id,
        string calldata name,
        string calldata endpoint,
        uint16 port
    ) external onlyAdmin {
        require(_serverIndexPlusOne[id] != 0, "not registered");
        require(bytes(endpoint).length > 0, "empty endpoint");
        require(port != 0, "zero port");
        Server storage server = _servers[id];
        server.name = name;
        server.endpoint = endpoint;
        server.port = port;
        emit ServerUpdated(id, name, endpoint, port);
    }

    /// @notice Remove a server from the registry (swap-and-pop).
    function removeServer(bytes32 id) external onlyAdmin {
        uint256 indexPlusOne = _serverIndexPlusOne[id];
        require(indexPlusOne != 0, "not registered");
        uint256 index = indexPlusOne - 1;
        bytes32 lastId = _serverIds[_serverIds.length - 1];
        if (lastId != id) {
            _serverIds[index] = lastId;
            _serverIndexPlusOne[lastId] = indexPlusOne;
        }
        _serverIds.pop();
        delete _serverIndexPlusOne[id];
        delete _servers[id];
        emit ServerRemoved(id);
    }

    function setServerActive(bytes32 id, bool active) external onlyAdmin {
        require(_serverIndexPlusOne[id] != 0, "not registered");
        _servers[id].active = active;
        emit ServerActiveChanged(id, active);
    }

    function getServer(bytes32 id) external view returns (Server memory) {
        require(_serverIndexPlusOne[id] != 0, "not registered");
        return _servers[id];
    }

    function isServerRegistered(bytes32 id) external view returns (bool) {
        return _serverIndexPlusOne[id] != 0;
    }

    function serverCount() external view returns (uint256) {
        return _serverIds.length;
    }

    /// @notice Page through server ids; read each with getServer().
    function listServerIds(uint256 offset, uint256 limit)
        external
        view
        returns (bytes32[] memory page)
    {
        return _page(_serverIds, offset, limit);
    }

    // ------------------------------------------------------------------
    // Users
    // ------------------------------------------------------------------
    function addUser(address user, bytes32 profileHash) external onlyAdmin {
        require(user != address(0), "zero address");
        require(_userIndexPlusOne[user] == 0, "already registered");
        _users[user] = User({
            profileHash: profileHash,
            active: true,
            addedAt: block.timestamp
        });
        _userAddrs.push(user);
        _userIndexPlusOne[user] = _userAddrs.length;
        emit UserAdded(user, profileHash);
    }

    function setUserActive(address user, bool active) external onlyAdmin {
        require(_userIndexPlusOne[user] != 0, "not registered");
        _users[user].active = active;
        emit UserActiveChanged(user, active);
    }

    function setUserProfileHash(address user, bytes32 profileHash)
        external
        onlyAdmin
    {
        require(_userIndexPlusOne[user] != 0, "not registered");
        _users[user].profileHash = profileHash;
        emit UserProfileChanged(user, profileHash);
    }

    function getUser(address user) external view returns (User memory) {
        require(_userIndexPlusOne[user] != 0, "not registered");
        return _users[user];
    }

    function isUserActive(address user) external view returns (bool) {
        return _userIndexPlusOne[user] != 0 && _users[user].active;
    }

    function userCount() external view returns (uint256) {
        return _userAddrs.length;
    }

    function listUsers(uint256 offset, uint256 limit)
        external
        view
        returns (address[] memory page)
    {
        uint256 total = _userAddrs.length;
        if (offset >= total) return new address[](0);
        uint256 end = offset + limit;
        if (end > total) end = total;
        page = new address[](end - offset);
        for (uint256 i = offset; i < end; i++) {
            page[i - offset] = _userAddrs[i];
        }
    }

    // ------------------------------------------------------------------
    // Subscriptions (token hashes only - see contract notice)
    // ------------------------------------------------------------------
    /// @notice Register a subscription by token hash.
    /// @param tokenHash keccak256(abi.encodePacked(token)) computed
    /// off-chain; never send the plaintext token in a transaction.
    /// @param serverId bytes32(0) for "any server".
    /// @param expiresAt unix seconds, 0 = no expiry.
    /// @param quotaBytes 0 = unlimited.
    function addSubscription(
        bytes32 tokenHash,
        address user,
        bytes32 serverId,
        uint64 expiresAt,
        uint256 quotaBytes
    ) external onlyAdmin {
        require(tokenHash != bytes32(0), "zero token hash");
        require(_subscriptions[tokenHash].user == address(0), "already registered");
        require(_userIndexPlusOne[user] != 0, "user not registered");
        if (serverId != bytes32(0)) {
            require(_serverIndexPlusOne[serverId] != 0, "server not registered");
        }
        _subscriptions[tokenHash] = Subscription({
            user: user,
            serverId: serverId,
            expiresAt: expiresAt,
            quotaBytes: quotaBytes,
            revoked: false,
            addedAt: block.timestamp
        });
        _subscriptionHashes.push(tokenHash);
        emit SubscriptionAdded(tokenHash, user, serverId, expiresAt, quotaBytes);
    }

    function revokeSubscription(bytes32 tokenHash) external onlyAdmin {
        require(_subscriptions[tokenHash].user != address(0), "not registered");
        _subscriptions[tokenHash].revoked = true;
        emit SubscriptionRevoked(tokenHash);
    }

    function extendSubscription(
        bytes32 tokenHash,
        uint64 expiresAt,
        uint256 quotaBytes
    ) external onlyAdmin {
        Subscription storage sub = _subscriptions[tokenHash];
        require(sub.user != address(0), "not registered");
        require(!sub.revoked, "revoked");
        sub.expiresAt = expiresAt;
        sub.quotaBytes = quotaBytes;
        emit SubscriptionExtended(tokenHash, expiresAt, quotaBytes);
    }

    function getSubscription(bytes32 tokenHash)
        external
        view
        returns (Subscription memory)
    {
        require(_subscriptions[tokenHash].user != address(0), "not registered");
        return _subscriptions[tokenHash];
    }

    /// @notice Validity check by hash (the form an agent should use:
    /// it hashes the presented /sub/<token> locally, then eth_calls).
    function isSubscriptionHashValid(bytes32 tokenHash)
        public
        view
        returns (bool)
    {
        Subscription storage sub = _subscriptions[tokenHash];
        if (sub.user == address(0) || sub.revoked) return false;
        if (!_users[sub.user].active) return false;
        if (sub.expiresAt != 0 && block.timestamp > sub.expiresAt) return false;
        if (sub.serverId != bytes32(0) && !_servers[sub.serverId].active) {
            return false;
        }
        return true;
    }

    /// @notice Convenience validity check by plaintext token.
    /// WARNING: only ever call this via read-only eth_call. Sending it
    /// as a transaction publishes the token on-chain forever.
    function isSubscriptionValid(string calldata token)
        external
        view
        returns (bool)
    {
        return isSubscriptionHashValid(keccak256(abi.encodePacked(token)));
    }

    function subscriptionCount() external view returns (uint256) {
        return _subscriptionHashes.length;
    }

    function listSubscriptionHashes(uint256 offset, uint256 limit)
        external
        view
        returns (bytes32[] memory page)
    {
        return _page(_subscriptionHashes, offset, limit);
    }

    // ------------------------------------------------------------------
    // Internal
    // ------------------------------------------------------------------
    function _page(bytes32[] storage all, uint256 offset, uint256 limit)
        internal
        view
        returns (bytes32[] memory page)
    {
        uint256 total = all.length;
        if (offset >= total) return new bytes32[](0);
        uint256 end = offset + limit;
        if (end > total) end = total;
        page = new bytes32[](end - offset);
        for (uint256 i = offset; i < end; i++) {
            page[i - offset] = all[i];
        }
    }
}
