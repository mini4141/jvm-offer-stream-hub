package hub.order;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.ResponseEntity;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestClient;

@RestController
public class OrderController {
    public record NewOrder(long offerId, int qty) {}
    record OfferPrice(BigDecimal price) {}

    private final OrderRepository orders;
    private final KafkaTemplate<String, String> kafka;
    private final ObjectMapper mapper;
    private final RestClient offerClient;

    public OrderController(OrderRepository orders, KafkaTemplate<String, String> kafka, ObjectMapper mapper,
                           @Value("${app.offer-service-url}") String offerServiceUrl) {
        this.orders = orders;
        this.kafka = kafka;
        this.mapper = mapper;
        this.offerClient = RestClient.builder().baseUrl(offerServiceUrl).build();
    }

    @PostMapping("/orders")
    public ResponseEntity<Order> create(@RequestBody NewOrder req) throws JsonProcessingException {
        OfferPrice offer = offerClient.get().uri("/offers/{id}", req.offerId()).retrieve().body(OfferPrice.class);
        Order order = orders.save(new Order(req.offerId(), req.qty(), offer.price()));
        kafka.send("orders.created", String.valueOf(order.getId()), mapper.writeValueAsString(
                Map.of("orderId", order.getId(), "offerId", order.getOfferId(), "qty", order.getQty(), "price", order.getPrice())));
        return ResponseEntity.ok(order);
    }

    @GetMapping("/orders/{id}")
    public ResponseEntity<Order> get(@PathVariable long id) {
        return orders.findById(id).map(ResponseEntity::ok).orElse(ResponseEntity.notFound().build());
    }
}
