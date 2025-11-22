// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Минимальный ERC20 интерфейс
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/// @title SimpleTokenTimelock
/// @notice Контракт для блокировки ERC20-токенов до определённого времени.
contract SimpleTokenTimelock {

    struct Lock {
        address token;
        uint256 amount;
        uint256 unlockTime;
        bool claimed;
        address sender;
    }

    // beneficiary => список локов
    mapping(address => Lock[]) public locks;

    event LockCreated(
        address indexed sender,
        address indexed beneficiary,
        address indexed token,
        uint256 amount,
        uint256 unlockTime,
        uint256 lockId
    );

    event LockClaimed(
        address indexed beneficiary,
        address indexed token,
        uint256 amount,
        uint256 lockId
    );

    /// @notice Создать лок для пользователя
    function createLock(
        address token,
        address beneficiary,
        uint256 amount,
        uint256 unlockTime
    ) external {
        require(token != address(0), "Token zero");
        require(beneficiary != address(0), "Beneficiary zero");
        require(amount > 0, "Amount zero");
        require(unlockTime > block.timestamp, "Unlock must be future");

        // Забираем токены на контракт
        bool ok = IERC20(token).transferFrom(msg.sender, address(this), amount);
        require(ok, "Transfer failed");

        Lock memory l = Lock({
            token: token,
            amount: amount,
            unlockTime: unlockTime,
            claimed: false,
            sender: msg.sender
        });

        locks[beneficiary].push(l);
        uint256 lockId = locks[beneficiary].length - 1;

        emit LockCreated(msg.sender, beneficiary, token, amount, unlockTime, lockId);
    }

    /// @notice Получатель забирает токены после времени разблокировки
    function claim(uint256 lockId) external {
        require(lockId < locks[msg.sender].length, "Lock not found");

        Lock storage l = locks[msg.sender][lockId];

        require(!l.claimed, "Already claimed");
        require(block.timestamp >= l.unlockTime, "Locked");

        l.claimed = true;

        bool ok = IERC20(l.token).transfer(msg.sender, l.amount);
        require(ok, "Transfer failed");

        emit LockClaimed(msg.sender, l.token, l.amount, lockId);
    }

    /// @notice Количество локов у пользователя
    function getLocksCount(address user) external view returns (uint256) {
        return locks[user].length;
    }
}