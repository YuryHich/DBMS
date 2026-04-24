SELECT *
FROM sys.fn_xe_file_target_read_file(
  N'/audit/lab3_xe*.xel',
  NULL,
  NULL,
  NULL
);
