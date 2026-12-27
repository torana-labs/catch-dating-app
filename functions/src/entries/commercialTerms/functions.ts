// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {manageCommercialTerms} from
  "../../domain/payments/commercialTerms/manageCommercialTerms";
export {adminListCommercialTerms} from
  "../../surfaces/admin/commercialTerms/adminListCommercialTerms";
