-- Security advisor: pin search_path on the two constant-table helpers.
alter function public._spin_slots() set search_path = public;
alter function public._missions() set search_path = public;
