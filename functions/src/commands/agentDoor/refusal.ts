/** A refusal the agent may read and act on. */
export class AgentDoorRefusal extends Error {}

/** Too many calls in a minute. Not logged, or a loop would flood the log. */
export class AgentRateRefusal extends AgentDoorRefusal {}
