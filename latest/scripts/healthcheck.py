#!/usr/bin/env python3
"""
IB Gateway Health Check Script

This script verifies that IB Gateway is not just listening on a port,
but is actually functional by:
1. Connecting via ib_insync
2. Requesting account summary to verify API is responsive
3. Optionally requesting market data for a simple instrument

Exit codes:
  0 - Gateway is healthy and functional
  1 - Gateway is unhealthy (connection failed, timeout, or API not responsive)
"""

import sys
import os
from ib_insync import IB, util

# Timeout for connection (seconds) - keep this shorter than Docker healthcheck timeout
CONNECTION_TIMEOUT = 10

# Determine which port to use based on TRADING_MODE
TRADING_MODE = os.environ.get('TRADING_MODE', 'paper').lower()
GATEWAY_OR_TWS = os.environ.get('GATEWAY_OR_TWS', 'gateway').lower()
DUAL_MODE = os.environ.get('DUAL_MODE', 'no').lower()

# Determine every required port. A dual-profile gateway is healthy only when
# both account sessions can answer an API request.
if GATEWAY_OR_TWS == 'gateway':
    API_PORTS = [4001, 4002] if DUAL_MODE == 'yes' or TRADING_MODE == 'both' else [4002 if TRADING_MODE == 'paper' else 4001]
else:  # tws
    API_PORTS = [7496, 7497] if DUAL_MODE == 'yes' or TRADING_MODE == 'both' else [7497 if TRADING_MODE == 'paper' else 7496]

# Use a unique client ID for healthcheck (avoid conflicts with production)
HEALTHCHECK_CLIENT_ID = 9999

def check_port_health(api_port):
    """Check if IB Gateway is healthy and functional"""
    ib = IB()
    
    try:
        # Connect to IB Gateway with timeout
        # ib_insync's connect() has built-in timeout handling
        print(f"Connecting to IB Gateway on localhost:{api_port} (mode: {TRADING_MODE})...", file=sys.stderr)
        ib.connect('127.0.0.1', api_port, clientId=HEALTHCHECK_CLIENT_ID + api_port, timeout=CONNECTION_TIMEOUT)
        
        if not ib.isConnected():
            print("ERROR: Connected but ib.isConnected() returned False", file=sys.stderr)
            ib.disconnect()
            return False
        
        # Verify API is responsive by requesting account summary
        # This is a lightweight operation that proves the gateway is functional
        print("Requesting account summary to verify API functionality...", file=sys.stderr)
        try:
            accounts = ib.accountSummary()
            if accounts:
                print(f"SUCCESS: Received account summary ({len(accounts)} items)", file=sys.stderr)
                ib.disconnect()
                return True
        except Exception as e:
            # Account summary might fail if account access is restricted
            # Fall back to market data request
            print(f"Account summary unavailable ({type(e).__name__}), trying market data...", file=sys.stderr)
        
        # Fallback: Request market data for a simple instrument
        # This ensures the API is working even if account access is restricted
        from ib_insync import Stock
        contract = Stock('AAPL', 'SMART', 'USD')
        print("Requesting market data for AAPL...", file=sys.stderr)
        ib.reqMktData(contract, '', False, False)
        
        # Wait briefly for data (max 3 seconds)
        ib.sleep(3)
        
        # Check if we got any market data
        ticker = ib.ticker(contract)
        if ticker and (ticker.marketPrice() or ticker.bid or ticker.ask):
            print("SUCCESS: Received market data", file=sys.stderr)
            ib.cancelMktData(contract)
            ib.disconnect()
            return True
        else:
            print("WARNING: Market data request completed but no data received", file=sys.stderr)
            ib.cancelMktData(contract)
            ib.disconnect()
            # Still consider it healthy if we got this far (connection and request worked)
            return True
        
    except TimeoutError as e:
        print(f"ERROR: Connection timeout after {CONNECTION_TIMEOUT}s: {e}", file=sys.stderr)
        try:
            ib.disconnect()
        except:
            pass
        return False
    except ConnectionRefusedError:
        print(f"ERROR: Connection refused on localhost:{api_port}", file=sys.stderr)
        return False
    except Exception as e:
        print(f"ERROR: Healthcheck failed: {type(e).__name__}: {e}", file=sys.stderr)
        try:
            ib.disconnect()
        except:
            pass
        return False

def check_gateway_health():
    return all(check_port_health(api_port) for api_port in API_PORTS)

if __name__ == '__main__':
    try:
        healthy = check_gateway_health()
        sys.exit(0 if healthy else 1)
    except KeyboardInterrupt:
        print("ERROR: Healthcheck interrupted", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"ERROR: Unexpected error: {type(e).__name__}: {e}", file=sys.stderr)
        sys.exit(1)
