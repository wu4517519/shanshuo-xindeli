%%%-------------------------------------------------------------------
%%% @author linzhaojie
%%% @copyright (C) 2015, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 30. 十一月 2015 10:45
%%%-------------------------------------------------------------------
-author("linzhaojie").
-ifdef(head_surface_hrl_flag).

-else.
-define(head_surface_hrl_flag, true).

-define(env_key_surface_ver_list, env_key_surface_ver_list).


-define(surface_version, 0).
-record(surface_bag, {
    ver = ?surface_version
    , cur_bid = 0
    , list = []
}).

-record(surface, {
    bid = 0
    , ctime = 0
    , ver = 0
}).

-record(survace_ver, {
    key = {}
    , ver = 0
}).

-endif.