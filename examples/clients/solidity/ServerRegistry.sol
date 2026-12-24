// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title ServerRegistry
/// @notice On-chain registry of secure-vpn-panel servers.
///
/// Honest scope note: a smart contract cannot run a VPN. It cannot open
/// sockets, tunnel traffic, or hold a WireGuard session. What it CAN do
/// is act as a public, tamper-evident directory: the owner publishes
/// which servers exist (name, endpoint host, port), and any client can
/// read that list from the chain instead of trusting a web page.
/// Never store agent tokens, private keys, or passwords here - every
/// value in a contract is public forever.
contract ServerRegistry {
    address public owner;

    struct Server {
        string name;      // e.g. "Frankfurt 1"
        string endpoint;  // host name or IP, e.g. "vpn.example.com"
        uint16 port;      // agent/API or WireGuard port, e.g. 8787 / 51820
        bool active;
        uint256 addedAt;  // block timestamp when registered
    }

    mapping(bytes32 => Server) private _servers;
    mapping(bytes32 => uint256) private _indexPlusOne; // 0 = not present
    bytes32[] private _ids;

    event ServerAdded(bytes32 indexed id, string name, string endpoint, uint16 port);
    event ServerRemoved(bytes32 indexed id);
    event ServerActiveChanged(bytes32 indexed id, bool active);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice Register a server. `id` is any unique key, e.g.
    /// keccak256("frankfurt-1").
    function addServer(
        bytes32 id,
        string calldata name,
        string calldata endpoint,
        uint16 port
    ) external onlyOwner {
        require(id != bytes32(0), "zero id");
        require(_indexPlusOne[id] == 0, "already registered");
        require(bytes(endpoint).length > 0, "empty endpoint");
        require(port != 0, "zero port");

        _servers[id] = Server({
            name: name,
            endpoint: endpoint,
            port: port,
            active: true,
            addedAt: block.timestamp
        });
        _ids.push(id);
        _indexPlusOne[id] = _ids.length; // index + 1
        emit ServerAdded(id, name, endpoint, port);
    }

    /// @notice Remove a server from the registry (swap-and-pop).
    function removeServer(bytes32 id) external onlyOwner {
        uint256 indexPlusOne = _indexPlusOne[id];
        require(indexPlusOne != 0, "not registered");

        uint256 index = indexPlusOne - 1;
        bytes32 lastId = _ids[_ids.length - 1];
        if (lastId != id) {
            _ids[index] = lastId;
            _indexPlusOne[lastId] = indexPlusOne;
        }
        _ids.pop();
        delete _indexPlusOne[id];
        delete _servers[id];
        emit ServerRemoved(id);
    }

    /// @notice Mark a server active/inactive without deleting it
    /// (e.g. while it is down for maintenance).
    function setActive(bytes32 id, bool active) external onlyOwner {
        require(_indexPlusOne[id] != 0, "not registered");
        _servers[id].active = active;
        emit ServerActiveChanged(id, active);
    }

    function getServer(bytes32 id) external view returns (Server memory) {
        require(_indexPlusOne[id] != 0, "not registered");
        return _servers[id];
    }

    function isRegistered(bytes32 id) external view returns (bool) {
        return _indexPlusOne[id] != 0;
    }

    function serverCount() external view returns (uint256) {
        return _ids.length;
    }

    /// @notice All registered server ids; read each with getServer().
    function listIds() external view returns (bytes32[] memory) {
        return _ids;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "zero address");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }
}
