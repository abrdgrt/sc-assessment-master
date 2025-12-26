pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // events
  event Transfer(address indexed from, address indexed to, uint256 value);
  event Approval(address indexed owner, address indexed spender, uint256 value);

  // allowances
  mapping(address => mapping(address => uint256)) private _allowances;

  // holder tracking
  address[] private _holders;
  mapping(address => uint256) private _holderIndex;

  // dividends
  mapping(address => uint256) private _withdrawableDividend;

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(balanceOf[msg.sender] >= value, "Insufficient balance");
    
    if (value > 0) {
      balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
      balanceOf[to] = balanceOf[to].add(value);
      
      // remove sender from holders if balance is 0
      if (_holderIndex[msg.sender] != 0 && balanceOf[msg.sender] == 0) {
        uint256 idx = _holderIndex[msg.sender] - 1;
        address last = _holders[_holders.length - 1];
        _holders[idx] = last;
        _holderIndex[last] = idx + 1;
        _holders.pop();
        _holderIndex[msg.sender] = 0;
      }
      
      // add receiver to holders if not already
      if (_holderIndex[to] == 0 && balanceOf[to] > 0) {
        _holders.push(to);
        _holderIndex[to] = _holders.length;
      }
    }
    
    emit Transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowances[msg.sender][spender] = value;
    emit Approval(msg.sender, spender, value);
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(balanceOf[from] >= value, "Insufficient balance");
    require(_allowances[from][msg.sender] >= value, "Insufficient allowance");
    
    if (value > 0) {
      balanceOf[from] = balanceOf[from].sub(value);
      balanceOf[to] = balanceOf[to].add(value);
      _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value);
      
      // remove from holders if balance is 0
      if (_holderIndex[from] != 0 && balanceOf[from] == 0) {
        uint256 idx = _holderIndex[from] - 1;
        address last = _holders[_holders.length - 1];
        _holders[idx] = last;
        _holderIndex[last] = idx + 1;
        _holders.pop();
        _holderIndex[from] = 0;
      }
      
      // add to holders if not already
      if (_holderIndex[to] == 0 && balanceOf[to] > 0) {
        _holders.push(to);
        _holderIndex[to] = _holders.length;
      }
    }
    
    emit Transfer(from, to, value);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must send ETH");
    
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
    
    // add to holders if not already
    if (_holderIndex[msg.sender] == 0) {
      _holders.push(msg.sender);
      _holderIndex[msg.sender] = _holders.length;
    }
    
    emit Transfer(address(0), msg.sender, msg.value);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    
    // remove from holders
    if (_holderIndex[msg.sender] != 0) {
      uint256 idx = _holderIndex[msg.sender] - 1;
      address last = _holders[_holders.length - 1];
      _holders[idx] = last;
      _holderIndex[last] = idx + 1;
      _holders.pop();
      _holderIndex[msg.sender] = 0;
    }
    
    dest.transfer(amount);
    emit Transfer(msg.sender, address(0), amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > _holders.length) {
      return address(0);
    }
    return _holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Must send ETH");
    
    for (uint256 i = 0; i < _holders.length; i++) {
      address holder = _holders[i];
      uint256 dividend = msg.value.mul(balanceOf[holder]).div(totalSupply);
      _withdrawableDividend[holder] = _withdrawableDividend[holder].add(dividend);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividend[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _withdrawableDividend[msg.sender];
    _withdrawableDividend[msg.sender] = 0;
    dest.transfer(amount);
  }
}