AccountReassignmentBatch b = new AccountReassignmentBatch();
b.isDryRun = true; // Déjalo en true para validar primero
Database.executeBatch(b, 20);