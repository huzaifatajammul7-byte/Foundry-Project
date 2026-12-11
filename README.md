# FoundryProject: Counter

A small, complete Foundry project. It teaches the full workflow: install, compile, test, deploy locally, deploy to Sepolia, interact, and verify.

- Contract: `Counter` (anyone can increment/decrement, only the owner can reset)
- Language: Solidity `0.8.24`
- Libraries: OpenZeppelin `v5.0.2` (`Ownable`), forge-std

```
FoundryProject/
├── src/
│   └── Counter.sol
├── test/
│   └── Counter.t.sol
├── script/
│   └── Counter.s.sol
├── lib/                 # dependencies (forge-std, OpenZeppelin)
├── foundry.toml
├── .env.example
└── README.md
```

---

## 1. Install Foundry on Windows with WSL Ubuntu

Foundry works best on Linux. On Windows you get Linux inside Windows with **WSL** (Windows Subsystem for Linux).

### 1.1 Install WSL (PowerShell as Administrator, once)

```powershell
wsl --install -d Ubuntu
```

Restart Windows if asked. Open **Ubuntu** from the Start menu and create a Linux username and password.

### 1.2 Install Foundry (inside Ubuntu)

```bash
sudo apt update && sudo apt upgrade -y        # update the package list and installed packages
sudo apt install -y git curl build-essential unzip   # git (for libraries), curl (downloads), compiler tools
curl -L https://foundry.paradigm.xyz | bash   # official installer: downloads "foundryup"
source ~/.bashrc                              # reload the shell so "foundryup" is found
foundryup                                     # installs the latest forge, cast, anvil, chisel
forge --version                               # confirm it works
```

Run `foundryup` again any time to update Foundry.

Tip: keep projects in your Linux home (`~/FoundryProject`), not in `/mnt/c/...`. Files on `/mnt/c` are much slower.

### 1.3 The four tools

| Tool | What it is | Example |
| --- | --- | --- |
| **forge** | Build, test, deploy and manage dependencies. The main tool. | `forge test` |
| **anvil** | A local blockchain with fake funded accounts. Instant and free. | `anvil` |
| **cast** | Command line to talk to any blockchain: read, send transactions, convert data, manage wallets. | `cast call ...` |
| **chisel** | An interactive Solidity "playground" (REPL) to try code line by line. | `chisel` |

---

## 2. Create the project

### Option A: from scratch with `forge init`

```bash
cd ~
forge init FoundryProject           # creates folders, foundry.toml, lib/forge-std and a git repo
cd FoundryProject
rm src/Counter.sol test/Counter.t.sol script/Counter.s.sol   # remove the example files
rm -rf .github
forge install OpenZeppelin/openzeppelin-contracts@v5.0.2
```

Then copy the files of this project over yours: `src/Counter.sol`, `test/Counter.t.sol`, `script/Counter.s.sol`, `foundry.toml`, `.env.example`, `README.md`.

### Option B: from the zip

```bash
cd ~
unzip FoundryProject.zip
cd FoundryProject
git init
forge install foundry-rs/forge-std
forge install OpenZeppelin/openzeppelin-contracts@v5.0.2
printf "cache/\nout/\nbroadcast/\n.env\n" > .gitignore
```

### Then, in both cases

```bash
cp .env.example .env     # needed before running forge, because foundry.toml reads variables from it
forge build
forge test
```

If your Foundry says `--no-commit` is required (old versions) add it to `forge install`. If it says `--no-commit` is unknown (new versions), do not use it.

---

## 3. Dependency management

Foundry does **not** use npm. Libraries are git repositories stored in `lib/` as **git submodules**.

| Command | What it does |
| --- | --- |
| `forge install owner/repo@tag` | Download a library into `lib/` and pin it to a tag (version). |
| `forge update lib/openzeppelin-contracts` | Update one library. |
| `forge remove openzeppelin-contracts` | Remove a library. |
| `git submodule update --init --recursive` | Download libraries after cloning a project (when `lib/` is empty). |
| `forge remappings` | Show how import paths are mapped. |

**Remappings** connect an import path to a real folder. In `foundry.toml`:

```toml
remappings = [
    "@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/",
    "forge-std/=lib/forge-std/src/",
]
```

So `import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";` loads `lib/openzeppelin-contracts/contracts/access/Ownable.sol`.

Always pin a version (`@v5.0.2`). Without it you get the latest code, and your build can change over time.

---

## 4. Foundry configuration (`foundry.toml`)

| Setting | Meaning |
| --- | --- |
| `src`, `test`, `script`, `out`, `libs` | Folder names. |
| `solc = "0.8.24"` | Exact Solidity compiler. Foundry downloads it automatically. |
| `evm_version = "cancun"` | Which EVM rules to compile for (Sepolia supports Cancun). |
| `optimizer`, `optimizer_runs = 200` | Smaller and cheaper bytecode. 200 is a balanced default. |
| `remappings` | See section 3. |
| `[fuzz] runs` | Random inputs per fuzz test. |
| `[invariant] runs, depth` | Number of random call sequences, and calls per sequence. |
| `fail_on_revert = false` | An invariant run does not fail only because a handler call reverted. |
| `[rpc_endpoints]` | Names for networks: `--rpc-url sepolia`. |
| `[etherscan]` | API key for verification. |
| `[profile.ci]` | Heavier settings: `FOUNDRY_PROFILE=ci forge test`. |

---

## 5. Foundry architecture and compilation

```
 .sol files ──forge build──> solc (compiler) ──> out/*.json  (ABI + bytecode)
     │                                                │
     │                                                ├── forge test   (runs tests in a fast built-in EVM)
     │                                                ├── forge script (simulate, then send transactions)
     │                                                └── forge create / verify-contract
     └── lib/ (OpenZeppelin, forge-std)  via remappings
```

**Compilation steps** (`forge build`):

1. Foundry reads `foundry.toml` and the remappings.
2. It finds every `.sol` file in `src`, `test`, `script` and the libraries they import.
3. It downloads the exact `solc` version if needed.
4. `solc` turns Solidity into **bytecode** (what the blockchain runs) and an **ABI** (the list of functions/events).
5. Results go to `out/`. Compiler cache goes to `cache/`. Only changed files are recompiled next time.

Contract names: `src/` is your real code, `test/` has tests (`*.t.sol`), `script/` has deploy scripts (`*.s.sol`).

---

## 6. The contract: `src/Counter.sol`

| Item | Description |
| --- | --- |
| `MAX_COUNT` | Constant, `1_000_000`. The counter can never go above it. |
| `s_count` | Private storage variable with the current count. (`s_` prefix = storage.) |
| `constructor(initialCount, initialOwner)` | Sets the start value and the owner (OpenZeppelin `Ownable`, which rejects `address(0)`). Reverts if `initialCount > MAX_COUNT`. |
| `increment()` | Adds 1. Reverts with `Counter__MaxCountExceeded` at the maximum. Emits `Incremented`. |
| `decrement()` | Subtracts 1. Reverts with `Counter__CannotDecrementBelowZero` at 0. Emits `Decremented`. |
| `reset()` | `onlyOwner`. Sets the count to 0. Emits `CounterReset`. |
| `getCount()` | View function that returns the count. |
| `owner()`, `transferOwnership()`, `renounceOwnership()` | Come from OpenZeppelin `Ownable`. |

Errors: `Counter__CannotDecrementBelowZero`, `Counter__MaxCountExceeded`. Custom errors cost less gas than `require` with a text message.

Events: `Incremented(caller, newCount)`, `Decremented(caller, newCount)`, `CounterReset(caller, previousCount)`.

Secure patterns used:

- **Checks, then effects:** conditions are checked first, then storage changes, then the event.
- **Custom errors** instead of strings.
- **Tested library for access control** (OpenZeppelin `Ownable`) instead of a home-made one.
- **Bounds:** a maximum value, and an explicit check before decrementing. `unchecked` is only used where it is proven safe (right after the `current == 0` check).
- **Compiler checks overflow** (Solidity 0.8+), so `s_count + 1` cannot silently wrap.
- **No external calls and no ETH handling,** so there is no reentrancy surface.
- **Exact compiler version** pinned in `foundry.toml`.

---

## 7. Testing

### 7.1 Testing lifecycle

1. `forge test` compiles the project.
2. For **every** test function, Foundry runs `setUp()` on a fresh copy of the EVM state, then runs the test. Tests never affect each other.
3. A test passes if it does not revert. `vm.expectRevert` flips this: the next call **must** revert.
4. **Fuzz tests** (functions with parameters) run many times with random inputs (`[fuzz] runs`).
5. **Invariant tests** (`invariant_...`) run random sequences of calls on the handler, and after every call check that the rules still hold.

### 7.2 Commands

```bash
forge build                          # compile everything
forge test                           # run all tests
forge test -vv                       # show logs
forge test -vvv                      # also show traces of failed tests
forge test -vvvv                     # show traces of all tests (very detailed)
forge test --match-test test_Reset   # tests whose name contains this text
forge test --match-contract CounterInvariantTest
forge test --fuzz-runs 1000          # more random inputs
forge test --gas-report              # gas used by each function
forge coverage                       # which lines/branches the tests cover
forge snapshot                       # saves gas usage of every test to .gas-snapshot
forge snapshot --check               # fails if gas usage changed (good for CI)
forge fmt                            # format the code
```

What `-v` levels show: `-v` nothing extra, `-vv` console logs, `-vvv` stack traces for failures, `-vvvv` traces for all tests plus setup, `-vvvvv` more detail.

`forge coverage` prints a table with the percent of lines, statements, branches and functions that tests touch. Aim for high coverage, but remember that 100% does not mean "no bugs".

`forge snapshot` writes `.gas-snapshot`. Commit it, then run `forge snapshot --check` later. If a code change makes functions more expensive, the check tells you.

### 7.3 What the tests cover

- **Unit:** constructor, increment, decrement, reset, ownership transfer and renounce.
- **Revert tests** (`vm.expectRevert`): counter at 0, counter at max, non-owner reset, invalid owner, initial count above max.
- **Event tests** (`vm.expectEmit`): all three events with exact values.
- **Prank tests** (`vm.prank`, `vm.startPrank`): calls from `alice` and from the owner.
- **Cheatcodes used:** `prank`, `startPrank`, `stopPrank`, `expectRevert`, `expectEmit`, `store`, `load`, `label`, `assume`, `envOr`, plus `makeAddr`, `bound`.
- **Assertions:** `assertEq`, `assertLt`, `assertLe`, `assertTrue`.
- **Fuzz:** valid and invalid initial counts, N increments, increment then decrement, any caller, any non-owner, reset from any starting value.
- **Invariant:** a handler contract makes only valid random calls; the tests check that the count equals the expected "ghost" value, never exceeds the max, the owner never changes, and `count = increments - decrements` when there were no resets.
- **Gas:** `gasleft()` measurements with upper limits.
- **Script:** the deploy script itself is tested.

---

## 8. Local blockchain: Anvil

Anvil starts a blockchain on your computer (`http://127.0.0.1:8545`, chain id `31337`) with 10 accounts holding 10000 fake ETH each. Transactions are mined instantly.

```bash
anvil                    # Terminal 1: leave it running
```

It prints the accounts and **private keys**. These keys are public knowledge, so they only have value on your local chain. Copy "Private Key (0)" into `ANVIL_PRIVATE_KEY` in `.env`.

---

## 9. Environment variables and key management

Copy `.env.example` to `.env`:

| Variable | Used for |
| --- | --- |
| `SEPOLIA_RPC_URL` | Connect to Sepolia (`--rpc-url sepolia`). |
| `ETHERSCAN_API_KEY` | Contract verification. |
| `ANVIL_RPC_URL` | Local node URL. |
| `ANVIL_PRIVATE_KEY` | Fake key from Anvil. |
| `INITIAL_COUNT` | Optional: starting value used by the deploy script. |
| `COUNTER_OWNER` | Optional: owner address used by the deploy script. |

Load them into your shell:

```bash
set -a; source .env; set +a
```

### Secure private key management

Rules:

1. **Never** write a private key in a `.sol` file, in `foundry.toml`, in the README, or in chat.
2. `.env` must be in `.gitignore`. Check: `grep -n "^.env" .gitignore`.
3. Use a **separate wallet** with test ETH only for Sepolia.
4. Prefer an **encrypted keystore** to a plain key in `.env`:

```bash
cast wallet new                                    # create a new wallet (shows address and private key once)
cast wallet import sepolia-deployer --interactive  # save a key encrypted with a password
cast wallet list                                   # list saved keystores
cast wallet address --account sepolia-deployer     # show the address of a keystore
```

`cast wallet import` stores the encrypted key in `~/.foundry/keystores`. You then sign with `--account sepolia-deployer` and type the password when asked. No raw key appears in your files or shell history.

Other `cast wallet` commands: `cast wallet sign` (sign a message), `cast wallet verify` (check a signature), `cast wallet vanity` (find addresses with a pattern).

---

## 10. Deployment

### 10.1 `forge script` (recommended)

A script is Solidity code that decides what to deploy. `script/Counter.s.sol` contains `DeployCounter`.

- `vm.startBroadcast()` / `vm.stopBroadcast()`: everything between them becomes a **real transaction**.
- The signer is **not** in the code. It comes from `--account` or `--private-key`.
- `INITIAL_COUNT` and `COUNTER_OWNER` are read with `vm.envOr` (with defaults).
- The owner defaults to the account that signs.

How `forge script` works:

1. **Simulation:** it runs the script on a copy of the target chain (nothing is sent).
2. **Broadcast:** only with `--broadcast` does it send the transactions.
3. It saves the results in `broadcast/Counter.s.sol/<chain id>/run-latest.json`.

**Dry run on the built-in local EVM (no node needed):**

```bash
forge script script/Counter.s.sol:DeployCounter
```

**Deploy to Anvil:**

```bash
# Terminal 1: anvil     Terminal 2:
set -a; source .env; set +a
forge script script/Counter.s.sol:DeployCounter \
  --rpc-url $ANVIL_RPC_URL \
  --private-key $ANVIL_PRIVATE_KEY \
  --broadcast -vvvv
```

Read the output for `Counter deployed at: 0x...` and keep that address.

Check that the printed `Owner:` is your address. If it is not, run again with `COUNTER_OWNER=<your address>` set in `.env`.

### 10.2 `forge create` (one contract, quick)

```bash
forge create src/Counter.sol:Counter \
  --rpc-url $ANVIL_RPC_URL \
  --private-key $ANVIL_PRIVATE_KEY \
  --broadcast \
  --constructor-args 0 <OWNER_ADDRESS>
```

`--constructor-args` must be the **last** option, and its values are in the order of the constructor: `initialCount`, then `initialOwner`. `forge create` is good for quick tests. Use `forge script` for real deployments because scripts are repeatable and testable. (Very old Foundry versions do not know `--broadcast` for `forge create`; remove it there.)

### 10.3 `cast call` and `cast send` (interact)

Replace `<COUNTER>` with your deployed address.

```bash
# READ (free, no transaction):
cast call <COUNTER> "getCount()(uint256)" --rpc-url $ANVIL_RPC_URL
cast call <COUNTER> "owner()(address)"    --rpc-url $ANVIL_RPC_URL
cast call <COUNTER> "MAX_COUNT()(uint256)" --rpc-url $ANVIL_RPC_URL

# WRITE (a real transaction, costs gas, needs a signer):
cast send <COUNTER> "increment()" --private-key $ANVIL_PRIVATE_KEY --rpc-url $ANVIL_RPC_URL
cast send <COUNTER> "decrement()" --private-key $ANVIL_PRIVATE_KEY --rpc-url $ANVIL_RPC_URL
cast send <COUNTER> "reset()"     --private-key $ANVIL_PRIVATE_KEY --rpc-url $ANVIL_RPC_URL
```

The text in quotes is the **function signature**. In `"getCount()(uint256)"`, the second pair of brackets is the return type, so `cast` decodes the answer for you.

Useful helpers:

```bash
cast balance <ADDRESS> --rpc-url $ANVIL_RPC_URL --ether     # ETH balance
cast receipt <TX_HASH> --rpc-url $ANVIL_RPC_URL             # result of a transaction
cast logs --address <COUNTER> --rpc-url $ANVIL_RPC_URL      # events
cast to-wei 1 ether                                         # unit conversion
cast sig "increment()"                                      # function selector
```

Transaction lifecycle: you sign a transaction, the node puts it in a block, the contract runs, state changes, events are saved in the receipt. On Anvil this takes a moment; on Sepolia about 12 seconds per block.

---

## 11. Sepolia

Sepolia is a public **test** network. Its ETH is free and has no value.

### 11.1 Preparation

1. Create a new test wallet: `cast wallet new` (do not reuse a real wallet).
2. Get Sepolia ETH from a faucet (search "Sepolia faucet"). Only a little is needed.
3. Create a free account at Alchemy, Infura or QuickNode, create a Sepolia app and copy the HTTPS URL into `SEPOLIA_RPC_URL`.
4. Create a free Etherscan API key and put it in `ETHERSCAN_API_KEY`.
5. Import the wallet key into an encrypted keystore:

```bash
cast wallet import sepolia-deployer --interactive
```

6. Check the balance:

```bash
cast balance $(cast wallet address --account sepolia-deployer) --rpc-url sepolia --ether
```

### 11.2 Deploy and verify

Dry run first (sends nothing):

```bash
forge script script/Counter.s.sol:DeployCounter --rpc-url sepolia --account sepolia-deployer -vvvv
```

Deploy and verify in one step:

```bash
forge script script/Counter.s.sol:DeployCounter \
  --rpc-url sepolia \
  --account sepolia-deployer \
  --broadcast \
  --verify \
  -vvvv
```

With a custom start value or owner, set `INITIAL_COUNT` or `COUNTER_OWNER` in `.env` first.

### 11.3 Contract verification

Verification uploads your source code to Etherscan. Etherscan compiles it and checks that it produces the same bytecode as the deployed contract. Then everybody can read and trust the code, and use the "Read/Write contract" tabs.

If `--verify` fails or you deployed earlier, verify by hand:

```bash
forge verify-contract <COUNTER> src/Counter.sol:Counter \
  --chain sepolia \
  --constructor-args $(cast abi-encode "constructor(uint256,address)" 0 <OWNER_ADDRESS>) \
  --etherscan-api-key $ETHERSCAN_API_KEY \
  --watch
```

The constructor arguments must be exactly the same as at deployment (here `0` and the owner). Compiler version and optimizer settings must match `foundry.toml`. If you get an API error, run `foundryup` (Etherscan changed its API, old Foundry versions can fail).

### 11.4 Interact on Sepolia

```bash
cast call <COUNTER> "getCount()(uint256)" --rpc-url sepolia
cast send <COUNTER> "increment()" --account sepolia-deployer --rpc-url sepolia
cast call <COUNTER> "getCount()(uint256)" --rpc-url sepolia
```

---

## 12. Security best practices (smart contracts and tooling)

Contract code:

- Use audited libraries (OpenZeppelin) for access control and tokens.
- Use custom errors and clear events.
- Validate all inputs; reject `address(0)` where it makes no sense.
- Follow checks-effects-interactions when sending ETH or calling other contracts, and add `ReentrancyGuard` when needed.
- Only use `unchecked` when you can prove it is safe.
- Pin the Solidity version and the library versions.
- Test failure paths as much as success paths; use fuzz and invariant tests for rules that must **always** hold.
- Get an independent audit before holding real money.

Keys and tooling:

- Never commit `.env`. Never share private keys or seed phrases.
- Use keystores (`cast wallet import`) and separate wallets for testing.
- Always do a dry run (no `--broadcast`) first.
- Check the chain id and address before sending (`cast chain-id --rpc-url sepolia` should print `11155111`).
- Verify your contracts on the block explorer.
- Keep Foundry updated with `foundryup`.

---

## 13. Troubleshooting

| Problem | Fix |
| --- | --- |
| `forge: command not found` | `source ~/.bashrc`, then `foundryup`. |
| `Source "@openzeppelin/..." not found` | Run the `forge install` commands; check `remappings`. |
| `Source "forge-std/..." not found` | `forge install foundry-rs/forge-std`. |
| `lib/` is empty after cloning | `git submodule update --init --recursive`. |
| Error about an environment variable | Create `.env` (`cp .env.example .env`) and fill it in. |
| `forge install` complains about git | Run `git init` first, or commit your changes. |
| Verification fails | Run `foundryup`; check constructor args and compiler settings. |
| Very slow builds | Move the project from `/mnt/c/...` to `~/`. |
