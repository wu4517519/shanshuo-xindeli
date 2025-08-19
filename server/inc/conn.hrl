%%----------------------------------------------------
%% 连接器相关数据结构定义
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-define(login_timeout, 30).      %% 登录超时
-define(recv_timeout, 600000).   %% socket超时10分钟
-define(bad_send_count_limit, 10).  %% 发送包失败上限
-define(role_max_recv_size, 512000).  %% 角色最大可读长度500KB
-define(cluster_max_recv_size, 10485760).  %% 集群连接最大可读长度10MB
-record(conn, {
        %% 控制对象 
        %% connector: 连接器自身
        %% object: 外部进程
        object              :: undefined | connector | role
        %% 连接器类型
        %% game_server: 游戏客户端
        %% monitor: 监控器
        %% tester: 测试器
        ,type = tester      :: game_server | monitor | tester
        %% 连接器的所有者帐号名
        ,account = <<>>     :: bitstring()
        %% 所属平台
        ,platform = <<>>    :: bitstring()
        %% 所属分区
        ,zone_id = 0        :: non_neg_integer()
        %% 已登录的角色
        ,role_id = 0        :: non_neg_integer()
        %% 受控对象的进程ID
        ,pid_object         :: undefined | pid()
        %% socket port
        ,socket             :: undefined | port()
        %% 客户端IP
        ,ip = {0, 0, 0, 0}  :: {0..255, 0..255, 0..255, 0..255}
        %% 客户端连接端口
        ,port = 1           :: pos_integer()
        %% 建立连接的时间
        ,connect_time = {0, 0, 0} :: {non_neg_integer(), non_neg_integer(), non_neg_integer()}
        %% 已接收的消息数量
        ,recv_count = 0     :: non_neg_integer()
        %% 最后一次检查时记录的已接收的消息数量
        ,last_recv_count = 0:: non_neg_integer()
        %% 已发送的消息数量
        ,send_count = 0     :: non_neg_integer()
        %% 发送错误次数
        ,error_send = 0     :: non_neg_integer()
        %% 记录客户端发送的错误数据包个数
        ,bad_req_count = 0  :: non_neg_integer()
        %% 内部循环计数器
        ,loop_counter = 0   :: non_neg_integer()
        ,max_recv_size = 1024   %% 最大可读长度
        ,debug = false          %% 是否DEBUG版本

        %% 包体长度
        ,length = 0         :: non_neg_integer()
        %% 当前包序
        ,seq = 0            :: non_neg_integer()
        %% 标识正在读取数据包头
        ,read_head = false  :: boolean()
        %% 托管账号(空表示自己登录 非空则是托管人登录)
        ,custodian = <<>>   :: bitstring()
        %% 托管角色ID
        ,custodian_id       :: undefined | {non_neg_integer(), bitstring(), non_neg_integer()}
        ,conn_pid
        %% 协议校对
        ,cmd_idx = 0     %% 当前包序号
        ,cmd_code = 0    %% 下一个协议号
        ,cmd_err = 0     %% 协议出错次数
    }
).
