%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 16. 五月 2017 19:33
%%%-------------------------------------------------------------------


-ifndef(BUFF_H_).
-define(BUFF_H_, 1).

-define(BUFF_VER, 1).

%% 战斗外buff

-record(role_buff_data, {bid, group, effect = [], end_time}).

-record(role_buff, {ver = ?BUFF_VER, buff_list = []::[#role_buff_data{}]}).



%% 配置表的数据

-record(buff_data, {bid ,name ,type ,time_type ,group ,effect = [] ,seconds }).

-endif.