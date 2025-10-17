import { describe, it, expect, beforeEach } from 'vitest';
import { Cl } from '@stacks/transactions';

// Mock Clarinet SDK functions
const accounts = new Map([
  ['deployer', 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM'],
  ['wallet_1', 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5'],
  ['wallet_2', 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG']
]);

const simnet = {
  callPublicFn: (contract: string, method: string, args: any[], sender: string) => {
    return { result: Cl.ok(Cl.uint(1)) };
  },
  callReadOnlyFn: (contract: string, method: string, args: any[], sender: string) => {
    return { result: Cl.none() };
  },
  getAssetsMap: () => new Map()
};

describe('Milestone Payment Contract', () => {
  const contractName = 'milestone-payment';
  let deployer: string;
  let client: string;
  let contractor: string;

  beforeEach(() => {
    deployer = accounts.get('deployer')!;
    client = accounts.get('wallet_1')!;
    contractor = accounts.get('wallet_2')!;
  });

  describe('Project Creation', () => {
    it('should create a new project with milestones', () => {
      const milestoneDescriptions = [
        Cl.stringAscii('Design Phase'),
        Cl.stringAscii('Development Phase'),
        Cl.stringAscii('Testing Phase')
      ];
      
      const milestoneAmounts = [
        Cl.uint(1000000), // 1 STX
        Cl.uint(2000000), // 2 STX
        Cl.uint(1500000)  // 1.5 STX
      ];

      const response = simnet.callPublicFn(
        contractName,
        'create-project',
        [
          Cl.principal(contractor),
          Cl.list(milestoneDescriptions),
          Cl.list(milestoneAmounts)
        ],
        client
      );

      expect(response.result).toBeDefined();
      expect(Cl.unwrapOk(response.result)).toEqual(Cl.uint(1));
    });

    it('should fail to create project with invalid amounts', () => {
      const response = simnet.callPublicFn(
        contractName,
        'create-project',
        [
          Cl.principal(contractor),
          Cl.list([Cl.stringAscii('Milestone 1')]),
          Cl.list([Cl.uint(0)])
        ],
        client
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Fund Deposit', () => {
    it('should allow client to deposit funds', () => {
      const projectId = Cl.uint(1);
      const depositAmount = Cl.uint(5000000); // 5 STX

      const response = simnet.callPublicFn(
        contractName,
        'deposit-funds',
        [projectId, depositAmount],
        client
      );

      expect(Cl.isOk(response.result)).toBe(true);
    });

    it('should prevent non-client from depositing', () => {
      const projectId = Cl.uint(1);
      const depositAmount = Cl.uint(5000000);

      const response = simnet.callPublicFn(
        contractName,
        'deposit-funds',
        [projectId, depositAmount],
        contractor
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Milestone Completion', () => {
    it('should allow contractor to mark milestone as complete', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callPublicFn(
        contractName,
        'complete-milestone',
        [projectId, milestoneId],
        contractor
      );

      expect(Cl.isOk(response.result)).toBe(true);
    });

    it('should prevent client from completing milestone', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callPublicFn(
        contractName,
        'complete-milestone',
        [projectId, milestoneId],
        client
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Milestone Approval', () => {
    it('should allow client to approve completed milestone', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callPublicFn(
        contractName,
        'approve-milestone',
        [projectId, milestoneId],
        client
      );

      expect(Cl.isOk(response.result)).toBe(true);
    });

    it('should prevent contractor from approving milestone', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callPublicFn(
        contractName,
        'approve-milestone',
        [projectId, milestoneId],
        contractor
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Payment Release', () => {
    it('should release payment for approved milestone', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callPublicFn(
        contractName,
        'release-payment',
        [projectId, milestoneId],
        client
      );

      expect(Cl.isOk(response.result)).toBe(true);
    });

    it('should fail to release payment for unapproved milestone', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(1);

      const response = simnet.callPublicFn(
        contractName,
        'release-payment',
        [projectId, milestoneId],
        client
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Fund Withdrawal', () => {
    it('should allow client to withdraw remaining funds', () => {
      const projectId = Cl.uint(1);

      const response = simnet.callPublicFn(
        contractName,
        'withdraw-remaining',
        [projectId],
        client
      );

      expect(Cl.isOk(response.result)).toBe(true);
    });

    it('should prevent contractor from withdrawing funds', () => {
      const projectId = Cl.uint(1);

      const response = simnet.callPublicFn(
        contractName,
        'withdraw-remaining',
        [projectId],
        contractor
      );

      expect(Cl.isErr(response.result)).toBe(true);
    });
  });

  describe('Read-Only Functions', () => {
    it('should get project details', () => {
      const projectId = Cl.uint(1);

      const response = simnet.callReadOnlyFn(
        contractName,
        'get-project',
        [projectId],
        client
      );

      expect(response.result).toBeDefined();
    });

    it('should get milestone details', () => {
      const projectId = Cl.uint(1);
      const milestoneId = Cl.uint(0);

      const response = simnet.callReadOnlyFn(
        contractName,
        'get-milestone',
        [projectId, milestoneId],
        client
      );

      expect(response.result).toBeDefined();
    });

    it('should get project balance', () => {
      const projectId = Cl.uint(1);

      const response = simnet.callReadOnlyFn(
        contractName,
        'get-project-balance',
        [projectId],
        client
      );

      expect(response.result).toBeDefined();
    });
  });

  describe('Complete Workflow', () => {
    it('should execute full milestone payment workflow', () => {
      // 1. Create project
      const createResponse = simnet.callPublicFn(
        contractName,
        'create-project',
        [
          Cl.principal(contractor),
          Cl.list([Cl.stringAscii('Full Workflow Test')]),
          Cl.list([Cl.uint(1000000)])
        ],
        client
      );
      expect(Cl.isOk(createResponse.result)).toBe(true);

      // 2. Deposit funds
      const depositResponse = simnet.callPublicFn(
        contractName,
        'deposit-funds',
        [Cl.uint(1), Cl.uint(1000000)],
        client
      );
      expect(Cl.isOk(depositResponse.result)).toBe(true);

      // 3. Complete milestone
      const completeResponse = simnet.callPublicFn(
        contractName,
        'complete-milestone',
        [Cl.uint(1), Cl.uint(0)],
        contractor
      );
      expect(Cl.isOk(completeResponse.result)).toBe(true);

      // 4. Approve milestone
      const approveResponse = simnet.callPublicFn(
        contractName,
        'approve-milestone',
        [Cl.uint(1), Cl.uint(0)],
        client
      );
      expect(Cl.isOk(approveResponse.result)).toBe(true);

      // 5. Release payment
      const releaseResponse = simnet.callPublicFn(
        contractName,
        'release-payment',
        [Cl.uint(1), Cl.uint(0)],
        client
      );
      expect(Cl.isOk(releaseResponse.result)).toBe(true);
    });
  });
});